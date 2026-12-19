package com.solapur.turf.payment;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.commission.CommissionCalculationService;
import com.solapur.turf.commission.CommissionRecord;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.PageResponse;
import com.solapur.turf.common.ResourceNotFoundException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.config.CashfreeConfig;
import com.solapur.turf.notification.EmailService;
import com.solapur.turf.notification.NotificationService;
import com.solapur.turf.refund.RefundService;
import com.solapur.turf.settlement.*;
import com.solapur.turf.turf.OwnerService;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import com.solapur.turf.wallet.TopUpRequest;
import com.solapur.turf.wallet.WalletService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.LocalDateTime;
import java.util.*;

@Service
@RequiredArgsConstructor
@Slf4j
public class CashfreePaymentService {

    private static final long WEBHOOK_MAX_AGE_SECONDS = 300L;

    private final CashfreeConfig cashfreeConfig;
    private final CashfreeApiClient cashfreeApiClient;
    private final CashfreeEasySplitService easySplitService;
    private final CommissionCalculationService commissionCalculationService;
    private final PaymentOrderRepository paymentOrderRepository;
    private final PaymentTransactionRepository paymentTransactionRepository;
    private final PaymentSplitRepository paymentSplitRepository;
    private final TransactionRepository transactionRepository;
    private final BookingRepository bookingRepository;
    private final UserRepository userRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final WalletService walletService;
    private final RefundService refundService;
    private final NotificationService notificationService;
    private final EmailService emailService;
    private final PaymentExceptionRepository paymentExceptionRepository;
    private final WebhookEventRepository webhookEventRepository;
    private final VendorAccountRepository vendorAccountRepository;
    private final SettlementRecordRepository settlementRecordRepository;
    private final ObjectMapper objectMapper;
    private final TimeProvider timeProvider;

    /**
     * Creates a server-calculated Cashfree PG order (with optional inline Easy Split when eligible).
     * Never trusts client-submitted amounts for bookings.
     */
    @Transactional
    public CashfreeOrderResponse createOrder(CashfreeOrderRequest request, UUID userId, String idempotencyKey) {
        String normalizedIdem = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey.trim()
                : null;

        if (normalizedIdem != null) {
            Optional<PaymentOrder> existingIdem = paymentOrderRepository.findByUserIdAndIdempotencyKey(userId, normalizedIdem);
            if (existingIdem.isPresent()) {
                return buildOrderResponse(existingIdem.get());
            }
        }

        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException("User", "id", userId));

        TransactionType txType = TransactionType.valueOf(
                request.getTransactionType() != null ? request.getTransactionType() : "BOOKING_PAYMENT");

        Booking booking = null;
        CommissionRecord commissionRecord = null;
        BigDecimal payable;

        if (txType == TransactionType.BOOKING_PAYMENT) {
            if (request.getBookingId() == null) {
                throw new ApiException("Booking ID is required for booking payment", HttpStatus.BAD_REQUEST);
            }
            booking = bookingRepository.findByIdForUpdate(request.getBookingId())
                    .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

            if (!booking.getUser().getId().equals(userId)) {
                throw new ApiException("Booking does not belong to current user", HttpStatus.FORBIDDEN);
            }
            if (booking.getPaymentStatus() == PaymentStatus.PAID || booking.getBookingStatus() == BookingStatus.CONFIRMED) {
                throw new ApiException("Booking is already paid", HttpStatus.CONFLICT);
            }
            if (booking.getBookingStatus() == BookingStatus.CANCELLED
                    || booking.getBookingStatus() == BookingStatus.EXPIRED
                    || booking.isReservationExpired(timeProvider.nowDateTime())) {
                throw new ApiException("Booking reservation has expired or is cancelled", HttpStatus.CONFLICT);
            }

            // Server calculates payable strictly from Booking.finalAmount (never client request amount)
            payable = booking.getFinalAmount().setScale(2, RoundingMode.HALF_UP);
            if (request.getAmount() != null && request.getAmount().setScale(2, RoundingMode.HALF_UP).compareTo(payable) != 0) {
                throw new ApiException("Submitted payment amount does not match server booking total", HttpStatus.BAD_REQUEST);
            }

            // Safe retry reuse if an active/created Cashfree order already matches the exact payable amount
            Optional<PaymentOrder> activeOrder = paymentOrderRepository
                    .findFirstByBookingIdAndProviderAndPaymentStatusInOrderByCreatedAtDesc(
                            booking.getId(),
                            PaymentGatewayProvider.CASHFREE,
                            List.of(PaymentOrderStatus.CREATED, PaymentOrderStatus.PENDING));
            if (activeOrder.isPresent() && activeOrder.get().getAmount().compareTo(payable) == 0) {
                return buildOrderResponse(activeOrder.get());
            }

            commissionRecord = commissionCalculationService.getOrCreateSnapshotForBooking(booking);
        } else if (txType == TransactionType.OWNER_SUBSCRIPTION) {
            if (request.getBookingId() != null) {
                throw new ApiException("Unexpected booking reference for owner subscription", HttpStatus.BAD_REQUEST);
            }
            turfOwnerRepository.findByUserId(userId)
                    .orElseThrow(() -> new ApiException("Owner profile not found", HttpStatus.NOT_FOUND));
            payable = OwnerService.SUBSCRIPTION_FEE_INR.setScale(2, RoundingMode.HALF_UP);
        } else if (txType == TransactionType.WALLET_TOPUP) {
            if (request.getBookingId() != null) {
                throw new ApiException("Unexpected booking reference for wallet top-up", HttpStatus.BAD_REQUEST);
            }
            payable = requirePositiveAmount(request.getAmount(), new BigDecimal("10.00"), new BigDecimal("50000.00"),
                    "Wallet top-up amount must be between ₹10 and ₹50,000");
        } else if (txType == TransactionType.TOURNAMENT_FEE) {
            if (request.getBookingId() != null) {
                throw new ApiException("Unexpected booking reference for tournament fee", HttpStatus.BAD_REQUEST);
            }
            payable = requirePositiveAmount(request.getAmount(), BigDecimal.ONE, new BigDecimal("100000.00"),
                    "Invalid tournament fee amount");
        } else {
            throw new ApiException("Unsupported transaction type", HttpStatus.BAD_REQUEST);
        }

        List<CashfreeApiClient.SplitInstruction> inlineSplits = (booking != null && booking.getTurf() != null)
                ? easySplitService.buildOrderSplitsIfEligible(booking.getTurf().getOwner(), commissionRecord)
                : List.of();

        String orderId = "cf_ord_" + UUID.randomUUID().toString().replace("-", "").substring(0, 18);
        CashfreeApiClient.GatewayOrderResult gwOrder = cashfreeApiClient.createOrder(
                orderId,
                payable,
                "INR",
                user.getId().toString(),
                user.getFullName(),
                user.getEmail(),
                user.getPhone(),
                inlineSplits,
                normalizedIdem != null ? normalizedIdem : orderId);

        if (gwOrder.paymentSessionId() == null || gwOrder.paymentSessionId().isBlank()) {
            throw new ApiException("Cashfree did not return a payment session ID", HttpStatus.BAD_GATEWAY);
        }

        PaymentOrder savedOrder = paymentOrderRepository.save(PaymentOrder.builder()
                .booking(booking)
                .user(user)
                .transactionType(txType)
                .provider(PaymentGatewayProvider.CASHFREE)
                .providerOrderId(orderId)
                .paymentSessionId(gwOrder.paymentSessionId())
                .amount(payable)
                .currency("INR")
                .paymentStatus(PaymentOrderStatus.PENDING)
                .commissionRecord(commissionRecord)
                .idempotencyKey(normalizedIdem)
                .build());

        // Mirror gateway transaction record so legacy queries, booking holds & refunds operate seamlessly
        transactionRepository.save(Transaction.builder()
                .user(user)
                .booking(booking)
                .transactionType(txType)
                .provider(PaymentGatewayProvider.CASHFREE.name())
                .amount(payable)
                .gatewayOrderId(orderId)
                .paymentSessionId(gwOrder.paymentSessionId())
                .status(TransactionStatus.PENDING)
                .build());

        if (booking != null) {
            booking.setPaymentProvider(PaymentGatewayProvider.CASHFREE.name());
            bookingRepository.save(booking);
            easySplitService.recordInitialSplitExpectation(
                    booking, savedOrder, commissionRecord, !inlineSplits.isEmpty());
        }

        return buildOrderResponse(savedOrder);
    }

    /**
     * Authoritative backend payment verification: always queries Cashfree PG API directly rather
     * than trusting Flutter callbacks.
     */
    @Transactional(noRollbackFor = ApiException.class)
    public PaymentVerificationResponse verifyPayment(
            CashfreeVerificationRequest request,
            UUID requestingUserId,
            boolean isAdmin) {
        return verifyAndSyncOrder(request.getOrderId(), requestingUserId, isAdmin, false);
    }

    @Transactional(noRollbackFor = ApiException.class)
    public PaymentVerificationResponse getOrderStatus(String orderId, UUID requestingUserId, boolean isAdmin) {
        return verifyAndSyncOrder(orderId, requestingUserId, isAdmin, false);
    }

    @Transactional(noRollbackFor = ApiException.class)
    public PaymentVerificationResponse reconcileOrder(String orderId) {
        PaymentOrder order = paymentOrderRepository.findByProviderOrderIdForUpdate(orderId)
                .orElseThrow(() -> new ApiException("Cashfree order not found: " + orderId, HttpStatus.NOT_FOUND));
        return verifyAndSyncOrder(orderId, order.getUser().getId(), true, true);
    }

    private PaymentVerificationResponse verifyAndSyncOrder(
            String orderId,
            UUID requestingUserId,
            boolean isAdmin,
            boolean fromReconcile) {

        PaymentOrder order = paymentOrderRepository.findByProviderOrderIdForUpdate(orderId)
                .orElseThrow(() -> new ApiException("Payment order not found", HttpStatus.NOT_FOUND));

        if (!isAdmin && !order.getUser().getId().equals(requestingUserId)) {
            throw new ApiException("Payment order does not belong to current user", HttpStatus.FORBIDDEN);
        }

        if (order.getPaymentStatus() == PaymentOrderStatus.SUCCESS
                || order.getPaymentStatus() == PaymentOrderStatus.PARTIALLY_REFUNDED
                || order.getPaymentStatus() == PaymentOrderStatus.REFUNDED) {
            return buildVerificationResponse(order, true, "Payment already verified");
        }

        List<CashfreeApiClient.GatewayPayment> payments = cashfreeApiClient.fetchOrderPayments(orderId);
        Optional<CashfreeApiClient.GatewayPayment> successOpt = payments.stream()
                .filter(p -> "SUCCESS".equalsIgnoreCase(p.paymentStatus()))
                .findFirst();

        if (successOpt.isPresent()) {
            return processVerifiedSuccess(order, successOpt.get(), fromReconcile, "BACKEND_VERIFY");
        }

        Optional<CashfreeApiClient.GatewayPayment> failedOpt = payments.stream()
                .filter(p -> "FAILED".equalsIgnoreCase(p.paymentStatus())
                        || "USER_DROPPED".equalsIgnoreCase(p.paymentStatus())
                        || "CANCELLED".equalsIgnoreCase(p.paymentStatus()))
                .findFirst();

        if (failedOpt.isPresent()) {
            return processGatewayFailure(order, failedOpt.get());
        }

        CashfreeApiClient.GatewayOrderResult gwOrder = cashfreeApiClient.fetchOrder(orderId);
        PaymentOrderStatus mappedStatus = PaymentOrderStatus.fromCashfreeOrderStatus(gwOrder.orderStatus());
        if (mappedStatus == PaymentOrderStatus.CANCELLED || mappedStatus == PaymentOrderStatus.FAILED) {
            if (order.getPaymentStatus().canTransitionTo(mappedStatus)) {
                order.setPaymentStatus(mappedStatus);
                paymentOrderRepository.save(order);
            }
        }

        return buildVerificationResponse(order, false, "Payment is currently " + order.getPaymentStatus());
    }

    /**
     * Verifies raw request body + Cashfree HMAC-SHA256 webhook signature + timestamp freshness,
     * guarantees idempotency via {@code webhook_events}, and confirms/fails/refunds transactions safely.
     */
    @Transactional(noRollbackFor = ApiException.class)
    public Map<String, Object> handleWebhook(String signature, String timestamp, byte[] rawBody) {
        String secret = cashfreeConfig.effectiveWebhookSecret();
        if (secret == null || secret.isBlank()) {
            throw new ApiException("Cashfree webhook secret is not configured", HttpStatus.SERVICE_UNAVAILABLE);
        }
        if (rawBody == null || rawBody.length == 0) {
            throw new ApiException("Empty webhook payload", HttpStatus.BAD_REQUEST);
        }

        validateWebhookTimestamp(timestamp);
        String payloadUtf8 = new String(rawBody, StandardCharsets.UTF_8);
        if (!verifyWebhookHmac(timestamp.trim(), payloadUtf8, signature.trim(), secret)) {
            log.warn("SECURITY: Invalid Cashfree webhook signature");
            throw new ApiException("Invalid Cashfree webhook signature", HttpStatus.BAD_REQUEST);
        }

        JsonNode root;
        try {
            root = objectMapper.readTree(rawBody);
        } catch (Exception ex) {
            throw new ApiException("Malformed JSON webhook payload", HttpStatus.BAD_REQUEST);
        }

        String eventType = root.path("type").asText("");
        JsonNode data = root.path("data");
        String orderId = data.path("order").path("order_id").asText("");
        String cfPaymentId = data.path("payment").path("cf_payment_id").asText("");
        String refundId = data.path("refund").path("refund_id").asText("");
        String settlementId = data.path("settlement").path("settlement_id").asText("");

        String entityKey = !cfPaymentId.isBlank() ? cfPaymentId
                : (!refundId.isBlank() ? refundId
                : (!settlementId.isBlank() ? settlementId : sha256Hex(rawBody)));
        String eventKey = "CF:" + eventType + ":" + entityKey;

        Optional<WebhookEvent> existingOpt = webhookEventRepository.findByEventId(eventKey);
        if (existingOpt.isPresent() && "PROCESSED".equalsIgnoreCase(existingOpt.get().getStatus())) {
            log.info("Skipping duplicate Cashfree webhook eventKey={}", eventKey);
            return Map.of("status", "DUPLICATE_IGNORED", "eventId", eventKey);
        }

        WebhookEvent webhookEvent = existingOpt.orElseGet(() -> WebhookEvent.builder()
                .eventId(eventKey)
                .eventType(eventType)
                .provider(PaymentGatewayProvider.CASHFREE.name())
                .eventTimestamp(timestamp)
                .receivedAt(timeProvider.nowDateTime())
                .gatewayOrderId(!orderId.isBlank() ? orderId : null)
                .gatewayPaymentId(!cfPaymentId.isBlank() ? cfPaymentId : (!refundId.isBlank() ? refundId : null))
                .payload(payloadUtf8.length() > 4000 ? payloadUtf8.substring(0, 4000) : payloadUtf8)
                .status("RECEIVED")
                .build());
        webhookEvent = webhookEventRepository.save(webhookEvent);

        try {
            switch (eventType.toUpperCase()) {
                case "PAYMENT_SUCCESS_WEBHOOK" -> handleWebhookPaymentSuccess(orderId, data);
                case "PAYMENT_FAILED_WEBHOOK", "PAYMENT_USER_DROPPED_WEBHOOK" -> handleWebhookPaymentFailure(orderId, data);
                case "REFUND_STATUS_WEBHOOK" -> {
                    String rStatus = data.path("refund").path("refund_status").asText("");
                    if (!refundId.isBlank()) {
                        refundService.handleGatewayRefundWebhook(
                                refundId,
                                "SUCCESS".equalsIgnoreCase(rStatus),
                                rStatus);
                    }
                }
                case "SETTLEMENT_SUCCESS", "EASY_SPLIT_SETTLEMENT" -> handleWebhookSettlement(data);
                default -> {
                    webhookEvent.setStatus("IGNORED");
                    webhookEvent.setProcessedAt(timeProvider.nowDateTime());
                    webhookEventRepository.save(webhookEvent);
                    return Map.of("status", "IGNORED", "eventId", eventKey);
                }
            }

            webhookEvent.setStatus("PROCESSED");
            webhookEvent.setProcessedAt(timeProvider.nowDateTime());
            webhookEvent.setErrorMessage(null);
            webhookEventRepository.save(webhookEvent);
            return Map.of("status", "PROCESSED", "eventId", eventKey);
        } catch (ApiException ex) {
            webhookEvent.setStatus("FAILED");
            webhookEvent.setErrorMessage(ex.getMessage());
            webhookEventRepository.save(webhookEvent);
            throw ex;
        } catch (Exception ex) {
            webhookEvent.setStatus("FAILED");
            webhookEvent.setErrorMessage(ex.getMessage());
            webhookEventRepository.save(webhookEvent);
            throw new ApiException("Cashfree webhook processing failed", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Transactional(readOnly = true)
    public PageResponse<CashfreeOrderResponse> listOrdersForAdmin(int page, int limit) {
        return new PageResponse<>(paymentOrderRepository
                .findAllByOrderByCreatedAtDesc(PageRequest.of(Math.max(0, page - 1), Math.max(1, limit)))
                .map(this::buildOrderResponse));
    }

    public static String signWebhookPayload(String timestamp, String rawJsonBody, String secret) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] digest = mac.doFinal((timestamp + rawJsonBody).getBytes(StandardCharsets.UTF_8));
            return Base64.getEncoder().encodeToString(digest);
        } catch (Exception ex) {
            throw new IllegalStateException("Could not compute Cashfree HMAC signature", ex);
        }
    }

    // ─── Internal Payment State Transitions ────────────────────────────────────

    private void handleWebhookPaymentSuccess(String orderId, JsonNode data) {
        if (orderId == null || orderId.isBlank()) {
            throw new ApiException("Webhook missing order_id", HttpStatus.BAD_REQUEST);
        }
        PaymentOrder order = paymentOrderRepository.findByProviderOrderIdForUpdate(orderId)
                .orElseThrow(() -> new ApiException("Cashfree order not found for webhook: " + orderId, HttpStatus.NOT_FOUND));

        JsonNode paymentNode = data.path("payment");
        String cfPaymentId = paymentNode.path("cf_payment_id").asText("");
        BigDecimal paymentAmount = paymentNode.hasNonNull("payment_amount")
                ? paymentNode.get("payment_amount").decimalValue()
                : BigDecimal.ZERO;
        String currency = paymentNode.path("payment_currency").asText("INR");
        String bankRef = paymentNode.path("bank_reference").asText(null);
        String paymentTime = paymentNode.path("payment_time").asText(null);
        String method = paymentNode.path("payment_group").asText("upi");
        String upiApp = paymentNode.path("payment_method").path("upi").path("upi_id").asText(null);

        CashfreeApiClient.GatewayPayment payment = new CashfreeApiClient.GatewayPayment(
                cfPaymentId, orderId, "SUCCESS", paymentAmount, currency, method, upiApp, bankRef, paymentTime, "Webhook success");
        processVerifiedSuccess(order, payment, true, "WEBHOOK");
    }

    private void handleWebhookPaymentFailure(String orderId, JsonNode data) {
        if (orderId == null || orderId.isBlank()) {
            return;
        }
        Optional<PaymentOrder> orderOpt = paymentOrderRepository.findByProviderOrderIdForUpdate(orderId);
        if (orderOpt.isEmpty()) {
            return;
        }
        PaymentOrder order = orderOpt.get();
        if (order.getPaymentStatus() == PaymentOrderStatus.SUCCESS) {
            return; // Never downgrade already captured payment
        }
        JsonNode paymentNode = data.path("payment");
        CashfreeApiClient.GatewayPayment payment = new CashfreeApiClient.GatewayPayment(
                paymentNode.path("cf_payment_id").asText(""),
                orderId,
                paymentNode.path("payment_status").asText("FAILED"),
                paymentNode.hasNonNull("payment_amount") ? paymentNode.get("payment_amount").decimalValue() : order.getAmount(),
                paymentNode.path("payment_currency").asText("INR"),
                paymentNode.path("payment_group").asText("upi"),
                null,
                paymentNode.path("bank_reference").asText(null),
                paymentNode.path("payment_time").asText(null),
                paymentNode.path("payment_message").asText("Payment failed"));
        processGatewayFailure(order, payment);
    }

    private void handleWebhookSettlement(JsonNode data) {
        JsonNode s = data.path("settlement");
        String settlementId = s.path("settlement_id").asText("");
        String vendorId = s.path("vendor_id").asText("");
        if (settlementId.isBlank() || vendorId.isBlank()) {
            return;
        }
        VendorAccount vendor = vendorAccountRepository.findByProviderVendorId(vendorId).orElse(null);
        if (vendor == null) {
            return;
        }
        if (settlementRecordRepository.findByProviderSettlementId(settlementId).isPresent()) {
            return;
        }
        BigDecimal amount = s.hasNonNull("amount") ? s.get("amount").decimalValue() : BigDecimal.ZERO;
        settlementRecordRepository.save(SettlementRecord.builder()
                .vendor(vendor)
                .providerSettlementId(settlementId)
                .settlementAmount(amount.setScale(2, RoundingMode.HALF_UP))
                .settlementStatus(CashfreeSettlementStatus.SETTLED)
                .settlementDate(timeProvider.nowDateTime())
                .utr(s.path("utr").asText(null))
                .build());
    }

    private PaymentVerificationResponse processVerifiedSuccess(
            PaymentOrder order,
            CashfreeApiClient.GatewayPayment payment,
            boolean fromWebhookOrReconcile,
            String source) {

        // Strict currency and amount check against backend order record
        BigDecimal gwAmount = payment.paymentAmount() != null
                ? payment.paymentAmount().setScale(2, RoundingMode.HALF_UP)
                : BigDecimal.ZERO;
        BigDecimal expectedAmount = order.getAmount().setScale(2, RoundingMode.HALF_UP);

        if (!"INR".equalsIgnoreCase(payment.paymentCurrency())
                || gwAmount.compareTo(expectedAmount) != 0
                || payment.cfPaymentId() == null
                || payment.cfPaymentId().isBlank()) {
            throw new ApiException("Cashfree captured payment currency/amount mismatch", HttpStatus.CONFLICT);
        }

        if (!order.getPaymentStatus().canTransitionTo(PaymentOrderStatus.SUCCESS)) {
            return buildVerificationResponse(order, false,
                    "Invalid payment state transition from " + order.getPaymentStatus());
        }

        LocalDateTime now = timeProvider.nowDateTime();

        // Idempotent upsert of PaymentTransaction by cfPaymentId
        PaymentTransaction pt = paymentTransactionRepository.findByProviderPaymentId(payment.cfPaymentId())
                .orElseGet(() -> paymentTransactionRepository.save(PaymentTransaction.builder()
                        .paymentOrder(order)
                        .providerPaymentId(payment.cfPaymentId())
                        .paymentMethod(payment.paymentMethod())
                        .upiApp(payment.upiApp())
                        .transactionAmount(gwAmount)
                        .transactionStatus("SUCCESS")
                        .bankReference(payment.bankReference())
                        .paymentTime(now)
                        .build()));

        order.setPaymentStatus(PaymentOrderStatus.SUCCESS);
        paymentOrderRepository.save(order);

        // Mirror into existing Transaction record for legacy receipt / refund / concurrency compatibility
        Transaction legacyTx = transactionRepository.findByGatewayOrderIdForUpdate(order.getProviderOrderId())
                .orElseGet(() -> Transaction.builder()
                        .user(order.getUser())
                        .booking(order.getBooking())
                        .transactionType(order.getTransactionType())
                        .provider(PaymentGatewayProvider.CASHFREE.name())
                        .amount(order.getAmount())
                        .gatewayOrderId(order.getProviderOrderId())
                        .paymentSessionId(order.getPaymentSessionId())
                        .build());
        legacyTx.setGatewayPaymentId(payment.cfPaymentId());
        legacyTx.setGatewaySignature(source);
        legacyTx.setPaymentMethodChannel(payment.paymentMethod());
        legacyTx.setProviderReference(payment.bankReference());
        legacyTx.setStatus(TransactionStatus.SUCCESS);
        transactionRepository.save(legacyTx);

        if (order.getTransactionType() == TransactionType.WALLET_TOPUP) {
            TopUpRequest topUpRequest = new TopUpRequest();
            topUpRequest.setAmount(order.getAmount());
            topUpRequest.setTransactionReference(payment.cfPaymentId());
            walletService.addFunds(order.getUser().getId(), topUpRequest);
            notificationService.sendPushNotification(order.getUser().getFcmToken(),
                    "Wallet Recharged", "₹" + order.getAmount() + " added to your wallet via UPI.");
            return buildVerificationResponse(order, true, "Wallet top-up verified");
        }

        if (order.getTransactionType() == TransactionType.OWNER_SUBSCRIPTION) {
            turfOwnerRepository.findByUserId(order.getUser().getId()).ifPresent(owner -> {
                LocalDateTime newExpiry = now.plusDays(30);
                if (owner.getSubscriptionExpiresAt() != null && owner.getSubscriptionExpiresAt().isAfter(now)) {
                    newExpiry = owner.getSubscriptionExpiresAt().plusDays(30);
                }
                owner.setSubscriptionExpiresAt(newExpiry);
                owner.setSubscriptionStatus("ACTIVE");
                turfOwnerRepository.save(owner);
            });
            return buildVerificationResponse(order, true, "Owner subscription verified");
        }

        if (order.getTransactionType() == TransactionType.BOOKING_PAYMENT && order.getBooking() != null) {
            Booking booking = bookingRepository.findByIdForUpdate(order.getBooking().getId())
                    .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

            if (booking.getBookingStatus() == BookingStatus.CONFIRMED && booking.getPaymentStatus() == PaymentStatus.PAID) {
                easySplitService.finalizeSplitAfterPayment(booking, order, order.getCommissionRecord());
                return buildVerificationResponse(order, true, "Booking already confirmed");
            }

            boolean isLateOrExpired = booking.getBookingStatus() == BookingStatus.EXPIRED
                    || booking.getBookingStatus() == BookingStatus.CANCELLED
                    || booking.isReservationExpired(now);

            if (isLateOrExpired || booking.getBookingStatus() != BookingStatus.PENDING) {
                if (!paymentExceptionRepository.existsByGatewayPaymentIdAndExceptionType(
                        payment.cfPaymentId(), "LATE_PAYMENT_AFTER_EXPIRY")) {
                    paymentExceptionRepository.save(PaymentException.builder()
                            .booking(booking)
                            .transaction(legacyTx)
                            .gatewayOrderId(order.getProviderOrderId())
                            .gatewayPaymentId(payment.cfPaymentId())
                            .amount(order.getAmount())
                            .exceptionType("LATE_PAYMENT_AFTER_EXPIRY")
                            .status("OPEN")
                            .resolutionNotes("Cashfree captured payment arrived after booking reservation ended ("
                                    + booking.getBookingStatus() + "). Requires refund/reconciliation.")
                            .build());
                }
                if (!fromWebhookOrReconcile) {
                    throw new ApiException(
                            "Reservation expired before payment confirmation; captured payment logged for refund/reconciliation",
                            HttpStatus.CONFLICT);
                }
                return buildVerificationResponse(order, false,
                        "Late payment recorded in payment exceptions for refund review");
            }

            booking.setPaymentStatus(PaymentStatus.PAID);
            booking.setBookingStatus(BookingStatus.CONFIRMED);
            booking.setPaymentProvider(PaymentGatewayProvider.CASHFREE.name());
            booking.setReservedUntil(null);
            bookingRepository.save(booking);

            easySplitService.finalizeSplitAfterPayment(booking, order, order.getCommissionRecord());

            notificationService.sendPushNotification(order.getUser().getFcmToken(),
                    "Slot Confirmed!", "Your booking at " + booking.getTurf().getName() + " is confirmed.");

            try {
                emailService.sendBookingConfirmation(
                        booking.getUser().getEmail(),
                        booking.getUser().getFullName(),
                        booking.getTurf().getName(),
                        booking.getBookingDate().toString(),
                        booking.getStartTime().toString(),
                        booking.getEndTime().toString(),
                        booking.getId().toString(),
                        booking.getFinalAmount() != null ? booking.getFinalAmount().doubleValue() : 0);
            } catch (Exception ex) {
                log.warn("Confirmation email failed for booking {}: {}", booking.getId(), ex.getMessage());
            }
        }

        return buildVerificationResponse(order, true, "Payment verified successfully");
    }

    private PaymentVerificationResponse processGatewayFailure(
            PaymentOrder order,
            CashfreeApiClient.GatewayPayment payment) {
        PaymentOrderStatus target = ("USER_DROPPED".equalsIgnoreCase(payment.paymentStatus())
                || "CANCELLED".equalsIgnoreCase(payment.paymentStatus()))
                ? PaymentOrderStatus.CANCELLED
                : PaymentOrderStatus.FAILED;

        if (order.getPaymentStatus().canTransitionTo(target)) {
            order.setPaymentStatus(target);
            paymentOrderRepository.save(order);
        }

        if (payment.cfPaymentId() != null && !payment.cfPaymentId().isBlank()
                && paymentTransactionRepository.findByProviderPaymentId(payment.cfPaymentId()).isEmpty()) {
            paymentTransactionRepository.save(PaymentTransaction.builder()
                    .paymentOrder(order)
                    .providerPaymentId(payment.cfPaymentId())
                    .paymentMethod(payment.paymentMethod())
                    .transactionAmount(payment.paymentAmount() != null ? payment.paymentAmount() : order.getAmount())
                    .transactionStatus(payment.paymentStatus())
                    .bankReference(payment.bankReference())
                    .failureReason(payment.paymentMessage())
                    .paymentTime(timeProvider.nowDateTime())
                    .build());
        }

        transactionRepository.findByGatewayOrderIdForUpdate(order.getProviderOrderId()).ifPresent(tx -> {
            if (tx.getStatus() == TransactionStatus.PENDING) {
                tx.setStatus(TransactionStatus.FAILED);
                if (payment.cfPaymentId() != null && !payment.cfPaymentId().isBlank()) {
                    tx.setGatewayPaymentId(payment.cfPaymentId());
                }
                tx.setError(payment.paymentMessage());
                transactionRepository.save(tx);
            }
        });

        if (order.getBooking() != null) {
            bookingRepository.findByIdForUpdate(order.getBooking().getId()).ifPresent(booking -> {
                if (booking.getBookingStatus() == BookingStatus.PENDING) {
                    booking.setPaymentStatus(PaymentStatus.FAILED);
                    bookingRepository.save(booking);
                }
            });
        }

        return buildVerificationResponse(order, false,
                payment.paymentMessage() != null ? payment.paymentMessage() : "Payment " + target.name());
    }

    private CashfreeOrderResponse buildOrderResponse(PaymentOrder order) {
        CommissionRecord rec = order.getCommissionRecord();
        Optional<PaymentSplit> split = order.getBooking() != null
                ? paymentSplitRepository.findFirstByBookingIdOrderByCreatedAtDesc(order.getBooking().getId())
                : Optional.empty();
        return CashfreeOrderResponse.builder()
                .id(order.getId())
                .bookingId(order.getBooking() != null ? order.getBooking().getId() : null)
                .provider(order.getProvider().name())
                .environment(cashfreeConfig.isProductionEnvironment() ? "PRODUCTION" : "SANDBOX")
                .orderId(order.getProviderOrderId())
                .paymentSessionId(order.getPaymentSessionId())
                .amount(order.getAmount())
                .currency(order.getCurrency())
                .paymentStatus(order.getPaymentStatus())
                .commissionPercentage(rec != null ? rec.getCommissionPercentage() : null)
                .commissionAmount(rec != null ? rec.getCommissionAmount() : null)
                .ownerAmount(rec != null ? rec.getOwnerAmount() : null)
                .splitStatus(split.map(s -> s.getSplitStatus().name()).orElse(null))
                .createdAt(order.getCreatedAt())
                .build();
    }

    private PaymentVerificationResponse buildVerificationResponse(
            PaymentOrder order,
            boolean verified,
            String message) {
        CommissionRecord rec = order.getCommissionRecord();
        Optional<PaymentSplit> split = order.getBooking() != null
                ? paymentSplitRepository.findFirstByBookingIdOrderByCreatedAtDesc(order.getBooking().getId())
                : Optional.empty();
        Optional<PaymentTransaction> latestSuccess = paymentTransactionRepository
                .findFirstByPaymentOrderIdAndTransactionStatusOrderByCreatedAtDesc(order.getId(), "SUCCESS");

        BookingStatus bookingStatus = null;
        if (order.getBooking() != null) {
            bookingStatus = bookingRepository.findById(order.getBooking().getId())
                    .map(Booking::getBookingStatus)
                    .orElse(order.getBooking().getBookingStatus());
        }

        return PaymentVerificationResponse.builder()
                .bookingId(order.getBooking() != null ? order.getBooking().getId() : null)
                .orderId(order.getProviderOrderId())
                .cfPaymentId(latestSuccess.map(PaymentTransaction::getProviderPaymentId).orElse(null))
                .provider(order.getProvider().name())
                .paymentStatus(order.getPaymentStatus())
                .bookingStatus(bookingStatus)
                .amount(order.getAmount())
                .currency(order.getCurrency())
                .paymentMethod(latestSuccess.map(PaymentTransaction::getPaymentMethod).orElse(null))
                .bankReference(latestSuccess.map(PaymentTransaction::getBankReference).orElse(null))
                .splitStatus(split.map(PaymentSplit::getSplitStatus).orElse(null))
                .splitReference(split.map(PaymentSplit::getProviderReference).orElse(null))
                .commissionAmount(rec != null ? rec.getCommissionAmount() : null)
                .ownerAmount(rec != null ? rec.getOwnerAmount() : null)
                .verified(verified)
                .message(message)
                .paymentTime(latestSuccess.map(PaymentTransaction::getPaymentTime).orElse(null))
                .build();
    }

    private BigDecimal requirePositiveAmount(BigDecimal raw, BigDecimal min, BigDecimal max, String message) {
        if (raw == null) {
            throw new ApiException(message, HttpStatus.BAD_REQUEST);
        }
        BigDecimal normalized = raw.setScale(2, RoundingMode.HALF_UP);
        if (normalized.compareTo(min) < 0 || normalized.compareTo(max) > 0) {
            throw new ApiException(message, HttpStatus.BAD_REQUEST);
        }
        return normalized;
    }

    private void validateWebhookTimestamp(String timestamp) {
        if (timestamp == null || timestamp.isBlank()) {
            throw new ApiException("Missing x-webhook-timestamp header", HttpStatus.BAD_REQUEST);
        }
        long rawTs;
        try {
            rawTs = Long.parseLong(timestamp.trim());
        } catch (NumberFormatException ex) {
            throw new ApiException("Invalid x-webhook-timestamp format", HttpStatus.BAD_REQUEST);
        }
        long epochSeconds = timestamp.trim().length() >= 13 ? rawTs / 1000L : rawTs;
        long nowSeconds = Instant.now().getEpochSecond();
        if (Math.abs(nowSeconds - epochSeconds) > WEBHOOK_MAX_AGE_SECONDS) {
            throw new ApiException("Webhook timestamp outside acceptable replay window", HttpStatus.BAD_REQUEST);
        }
    }

    private boolean verifyWebhookHmac(String timestamp, String rawBody, String providedSig, String secret) {
        String expected = signWebhookPayload(timestamp, rawBody, secret);
        return MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8),
                providedSig.getBytes(StandardCharsets.UTF_8));
    }

    private String sha256Hex(byte[] input) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(input);
            return HexFormat.of().formatHex(digest);
        } catch (Exception ex) {
            return UUID.randomUUID().toString();
        }
    }
}
