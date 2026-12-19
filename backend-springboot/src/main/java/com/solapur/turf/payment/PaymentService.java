package com.solapur.turf.payment;

import com.razorpay.Order;
import com.razorpay.Payment;
import com.razorpay.RazorpayClient;
import com.razorpay.Utils;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.notification.EmailService;
import com.solapur.turf.notification.NotificationService;
import com.solapur.turf.refund.RefundService;
import com.solapur.turf.turf.OwnerService;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import com.solapur.turf.wallet.TopUpRequest;
import com.solapur.turf.wallet.WalletService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.json.JSONObject;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.LocalDateTime;
import java.util.HexFormat;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class PaymentService {

    private final RazorpayClient razorpayClient;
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
    private final TimeProvider timeProvider;
    private final Environment environment;

    @Value("${razorpay.key.id:}")
    private String keyId;

    @Value("${razorpay.key.secret}")
    private String keySecret;

    @Value("${razorpay.webhook.secret:}")
    private String webhookSecret;

    public static boolean isSandboxKey(String razorpayKey) {
        return razorpayKey == null || razorpayKey.isBlank()
                || razorpayKey.startsWith("rzp_test_dummy")
                || razorpayKey.startsWith("ci-")
                || "rzp_test_dev_placeholder".equals(razorpayKey)
                || "rzp_test_replace_with_your_test_key".equals(razorpayKey);
    }

    @Transactional
    public void handleWebhook(String payload, String signature, String eventIdHeader) {
        if (webhookSecret == null || webhookSecret.isBlank()) {
            throw new ApiException("Webhook secret not configured", HttpStatus.SERVICE_UNAVAILABLE);
        }

        try {
            boolean isValid = Utils.verifyWebhookSignature(payload, signature, webhookSecret);
            if (!isValid) {
                log.error("Invalid webhook signature received from Razorpay");
                throw new ApiException("Invalid webhook signature", HttpStatus.BAD_REQUEST);
            }
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException("Invalid webhook signature", HttpStatus.BAD_REQUEST);
        }

        JSONObject event = new JSONObject(payload);
        String eventName = event.optString("event", "");
        JSONObject payloadObj = event.optJSONObject("payload");
        if (payloadObj == null) return;

        JSONObject paymentEntity = payloadObj.has("payment")
                ? payloadObj.getJSONObject("payment").optJSONObject("entity")
                : null;
        JSONObject refundEntity = payloadObj.has("refund")
                ? payloadObj.getJSONObject("refund").optJSONObject("entity")
                : null;

        String orderId = paymentEntity != null ? paymentEntity.optString("order_id", "") : "";
        String paymentId = paymentEntity != null ? paymentEntity.optString("id", "") : "";
        String refundId = refundEntity != null ? refundEntity.optString("id", "") : "";
        String entityKey = !paymentId.isBlank() ? paymentId : (!refundId.isBlank() ? refundId : sha256Hex(payload));
        String eventKey = (eventIdHeader != null && !eventIdHeader.isBlank())
                ? eventIdHeader.trim()
                : eventName + ":" + entityKey;

        if (webhookEventRepository.findByEventId(eventKey).isPresent()) {
            log.info("Skipping duplicate webhook eventKey={}", eventKey);
            return;
        }

        WebhookEvent webhookLog = webhookEventRepository.save(WebhookEvent.builder()
                .eventId(eventKey)
                .eventType(eventName)
                .gatewayOrderId(orderId)
                .gatewayPaymentId(!paymentId.isBlank() ? paymentId : refundId)
                .payload(payload.length() > 4000 ? payload.substring(0, 4000) : payload)
                .status("RECEIVED")
                .build());

        try {
            if ("refund.processed".equals(eventName) || "refund.failed".equals(eventName)) {
                if (!refundId.isBlank()) {
                    refundService.handleGatewayRefundWebhook(
                            refundId,
                            "refund.processed".equals(eventName),
                            refundEntity.optString("status", ""));
                    webhookLog.setStatus("PROCESSED");
                } else {
                    webhookLog.setStatus("IGNORED");
                }
                webhookLog.setProcessedAt(timeProvider.nowDateTime());
                webhookEventRepository.save(webhookLog);
                return;
            }

            if (!"payment.captured".equals(eventName) && !"payment.failed".equals(eventName)) {
                webhookLog.setStatus("IGNORED");
                webhookLog.setProcessedAt(timeProvider.nowDateTime());
                webhookEventRepository.save(webhookLog);
                return;
            }

            if (orderId.isBlank()) {
                webhookLog.setStatus("IGNORED");
                webhookLog.setProcessedAt(timeProvider.nowDateTime());
                webhookEventRepository.save(webhookLog);
                return;
            }

            Transaction transaction = transactionRepository.findByGatewayOrderIdForUpdate(orderId).orElse(null);
            if (transaction == null) {
                log.warn("Transaction not found for webhook orderId={}", orderId);
                webhookLog.setStatus("UNMATCHED");
                webhookLog.setProcessedAt(timeProvider.nowDateTime());
                webhookEventRepository.save(webhookLog);
                return;
            }

            if ("payment.captured".equals(eventName)) {
                if (transaction.getStatus() != TransactionStatus.SUCCESS) {
                    validateCapturedPayment(transaction, paymentEntity, paymentId);
                    processSuccessfulPayment(transaction, paymentId, signature, true);
                }
            } else if ("payment.failed".equals(eventName)) {
                if (transaction.getStatus() == TransactionStatus.PENDING) {
                    processFailedPayment(transaction, paymentId, paymentEntity.optString("error_description", "Payment failed"));
                }
            }

            webhookLog.setStatus("PROCESSED");
            webhookLog.setProcessedAt(timeProvider.nowDateTime());
            webhookEventRepository.save(webhookLog);
        } catch (ApiException e) {
            webhookLog.setStatus("FAILED");
            webhookLog.setErrorMessage(e.getMessage());
            webhookLog.setProcessedAt(timeProvider.nowDateTime());
            webhookEventRepository.save(webhookLog);
            throw e;
        } catch (Exception e) {
            webhookLog.setStatus("FAILED");
            webhookLog.setErrorMessage(e.getMessage());
            webhookLog.setProcessedAt(timeProvider.nowDateTime());
            webhookEventRepository.save(webhookLog);
            throw new ApiException("Webhook processing failed", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Transactional
    public PaymentOrderResponse createOrder(PaymentOrderRequest request, UUID userId) {
        try {
            User user = userRepository.findById(userId)
                    .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
            if (!"INR".equals(request.getCurrency())) {
                throw new ApiException("Only INR is supported", HttpStatus.BAD_REQUEST);
            }
            TransactionType txType = TransactionType.valueOf(request.getTransactionType());
            Booking booking = null;
            BigDecimal payable = request.getAmount();

            if (txType == TransactionType.BOOKING_PAYMENT) {
                if (request.getBookingId() == null) {
                    throw new ApiException("Booking is required", HttpStatus.BAD_REQUEST);
                }
                booking = bookingRepository.findByIdForUpdate(request.getBookingId())
                        .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));
                if (!booking.getUser().getId().equals(userId)) {
                    throw new ApiException("Booking does not belong to you", HttpStatus.FORBIDDEN);
                }
                if (booking.getBookingStatus() == BookingStatus.CANCELLED
                        || booking.getBookingStatus() == BookingStatus.EXPIRED
                        || booking.getBookingStatus() == BookingStatus.COMPLETED
                        || booking.getPaymentStatus() == PaymentStatus.PAID
                        || booking.getPaymentStatus() == PaymentStatus.REFUNDED) {
                    throw new ApiException("Booking is not payable", HttpStatus.CONFLICT);
                }
                LocalDateTime now = timeProvider.nowDateTime();
                if (booking.isReservationExpired(now)) {
                    booking.setBookingStatus(BookingStatus.EXPIRED);
                    booking.setExpiredAt(now);
                    bookingRepository.save(booking);
                    throw new ApiException("Booking reservation has expired. Please select the slot again.", HttpStatus.CONFLICT);
                }

                payable = booking.getAdvanceAmount();
                if (payable == null || request.getAmount() == null || payable.compareTo(request.getAmount()) != 0) {
                    throw new ApiException("Payment amount does not match booking", HttpStatus.BAD_REQUEST);
                }

                // Safe payment retry: reuse existing PENDING gateway order for this booking if amount matches
                Optional<Transaction> existingPending = transactionRepository
                        .findFirstByBookingIdAndStatusAndTransactionTypeOrderByCreatedAtDesc(
                                booking.getId(), TransactionStatus.PENDING, TransactionType.BOOKING_PAYMENT);
                if (existingPending.isPresent() && existingPending.get().getAmount().compareTo(payable) == 0) {
                    return PaymentOrderResponse.builder()
                            .id(existingPending.get().getGatewayOrderId())
                            .currency("INR")
                            .amount(payable.movePointRight(2).intValueExact())
                            .status("created")
                            .build();
                }
            } else if (txType == TransactionType.OWNER_SUBSCRIPTION) {
                if (request.getBookingId() != null) {
                    throw new ApiException("Unexpected booking reference", HttpStatus.BAD_REQUEST);
                }
                turfOwnerRepository.findByUserId(userId)
                        .orElseThrow(() -> new ApiException("Owner profile not found", HttpStatus.NOT_FOUND));
                payable = OwnerService.SUBSCRIPTION_FEE_INR;
                if (request.getAmount() != null && payable.compareTo(request.getAmount()) != 0) {
                    throw new ApiException("Subscription amount must be ₹" + payable, HttpStatus.BAD_REQUEST);
                }
            } else if (txType == TransactionType.WALLET_TOPUP) {
                if (request.getBookingId() != null) {
                    throw new ApiException("Unexpected booking reference", HttpStatus.BAD_REQUEST);
                }
                if (payable == null || payable.compareTo(new BigDecimal("10.00")) < 0
                        || payable.compareTo(new BigDecimal("50000.00")) > 0) {
                    throw new ApiException("Wallet top-up amount must be between ₹10 and ₹50,000", HttpStatus.BAD_REQUEST);
                }
            } else if (txType == TransactionType.TOURNAMENT_FEE) {
                if (request.getBookingId() != null) {
                    throw new ApiException("Unexpected booking reference", HttpStatus.BAD_REQUEST);
                }
                if (payable == null || payable.compareTo(BigDecimal.ONE) < 0
                        || payable.compareTo(new BigDecimal("100000.00")) > 0) {
                    throw new ApiException("Invalid tournament registration fee", HttpStatus.BAD_REQUEST);
                }
            } else if (request.getBookingId() != null) {
                throw new ApiException("Unexpected booking reference", HttpStatus.BAD_REQUEST);
            }

            if (payable == null || payable.compareTo(BigDecimal.ONE) < 0) {
                throw new ApiException("Invalid payment amount", HttpStatus.BAD_REQUEST);
            }

            int amountInPaise = payable.movePointRight(2).intValueExact();
            String orderId;
            String orderCurrency = "INR";
            int orderAmount = amountInPaise;
            String orderStatus = "created";

            boolean isProd = java.util.Arrays.asList(environment.getActiveProfiles()).contains("prod");
            if (!isProd && isSandboxKey(keyId)) {
                orderId = "order_dev_" + UUID.randomUUID().toString().replace("-", "").substring(0, 14);
                log.debug("Generated local dev sandbox Razorpay orderId={}", orderId);
            } else {
                JSONObject orderRequest = new JSONObject();
                orderRequest.put("amount", amountInPaise);
                orderRequest.put("currency", "INR");
                orderRequest.put("receipt", "txn_" + UUID.randomUUID().toString().substring(0, 12));
                Order order = razorpayClient.orders.create(orderRequest);
                orderId = order.get("id");
                orderCurrency = order.get("currency");
                orderAmount = order.get("amount");
                orderStatus = order.get("status");
            }

            Transaction transaction = Transaction.builder()
                    .user(user)
                    .booking(booking)
                    .transactionType(txType)
                    .amount(payable)
                    .gatewayOrderId(orderId)
                    .status(TransactionStatus.PENDING)
                    .build();
            transactionRepository.save(transaction);

            return PaymentOrderResponse.builder()
                    .id(orderId)
                    .currency(orderCurrency)
                    .amount(orderAmount)
                    .status(orderStatus)
                    .build();
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.error("Error creating Razorpay order: {}", e.getMessage());
            throw new ApiException("Could not create payment order", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Transactional(noRollbackFor = ApiException.class)
    public boolean verifySignature(PaymentVerificationRequest request, UUID userId) {
        try {
            JSONObject options = new JSONObject();
            options.put("razorpay_order_id", request.getRazorpayOrderId());
            options.put("razorpay_payment_id", request.getRazorpayPaymentId());
            options.put("razorpay_signature", request.getRazorpaySignature());

            boolean isValid = Utils.verifyPaymentSignature(options, keySecret);
            if (!isValid) {
                return false;
            }

            Transaction transaction = transactionRepository.findByGatewayOrderIdForUpdate(request.getRazorpayOrderId())
                    .orElseThrow(() -> new ApiException("Transaction not found", HttpStatus.NOT_FOUND));

            if (!transaction.getUser().getId().equals(userId)) {
                log.warn("User {} tried to verify transaction {} belonging to another user", userId, transaction.getId());
                throw new ApiException("Transaction does not belong to you", HttpStatus.FORBIDDEN);
            }

            if (transaction.getStatus() == TransactionStatus.SUCCESS) {
                return true;
            }

            Payment payment = razorpayClient.payments.fetch(request.getRazorpayPaymentId());
            validateCapturedPayment(transaction, payment.toJson(), request.getRazorpayPaymentId());
            processSuccessfulPayment(transaction, request.getRazorpayPaymentId(), request.getRazorpaySignature(), false);
            return true;
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.error("Signature verification failed: {}", e.getMessage());
            throw new ApiException("Payment verification failed", HttpStatus.BAD_REQUEST);
        }
    }

    @Transactional
    public void handlePaymentFailure(PaymentFailureRequest request, UUID userId) {
        Transaction transaction = transactionRepository.findByGatewayOrderIdForUpdate(request.getRazorpayOrderId())
                .orElseThrow(() -> new ApiException("Transaction not found", HttpStatus.NOT_FOUND));

        if (!transaction.getUser().getId().equals(userId)) {
            throw new ApiException("Transaction does not belong to you", HttpStatus.FORBIDDEN);
        }
        if (transaction.getStatus() != TransactionStatus.PENDING) {
            return;
        }

        transaction.setStatus(TransactionStatus.FAILED);
        if (request.getRazorpayPaymentId() != null && !request.getRazorpayPaymentId().isBlank()) {
            transaction.setGatewayPaymentId(request.getRazorpayPaymentId());
        }
        transaction.setError(request.getErrorCode() + ": " + request.getErrorDescription());
        transactionRepository.save(transaction);

        // Keep booking in PENDING until reservation expires so the user can retry payment safely
        if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT && transaction.getBooking() != null) {
            Booking booking = bookingRepository.findByIdForUpdate(transaction.getBooking().getId()).orElse(null);
            if (booking != null && booking.getBookingStatus() == BookingStatus.PENDING) {
                booking.setPaymentStatus(PaymentStatus.FAILED);
                bookingRepository.save(booking);
            }
        }
    }

    @Transactional(noRollbackFor = ApiException.class)
    public PaymentReceiptDto reconcileBookingPayment(UUID bookingId, UUID requestingUserId, boolean isAdmin) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

        if (!isAdmin && !booking.getUser().getId().equals(requestingUserId)) {
            throw new ApiException("You do not have access to this booking", HttpStatus.FORBIDDEN);
        }

        if (booking.getPaymentStatus() != PaymentStatus.PAID) {
            Optional<Transaction> latestTxOpt = transactionRepository
                    .findFirstByBookingIdAndTransactionTypeOrderByCreatedAtDesc(bookingId, TransactionType.BOOKING_PAYMENT);
            if (latestTxOpt.isPresent()) {
                Transaction tx = latestTxOpt.get();
                try {
                    List<Payment> payments = razorpayClient.orders.fetchPayments(tx.getGatewayOrderId());
                    for (Payment p : payments) {
                        JSONObject json = p.toJson();
                        if ("captured".equals(json.optString("status"))) {
                            String paymentId = json.optString("id");
                            validateCapturedPayment(tx, json, paymentId);
                            processSuccessfulPayment(tx, paymentId, "RECONCILED_FROM_GATEWAY", true);
                            break;
                        }
                    }
                } catch (ApiException e) {
                    throw e;
                } catch (Exception e) {
                    log.warn("Gateway reconciliation lookup failed for bookingId={}: {}", bookingId, e.getMessage());
                }
            }
        }

        return buildReceiptDto(bookingRepository.findById(bookingId).orElse(booking));
    }

    @Transactional(readOnly = true)
    public PaymentReceiptDto getBookingPaymentReceipt(UUID bookingId, UUID requestingUserId, boolean isAdmin) {
        Booking booking = bookingRepository.findById(bookingId)
                .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

        boolean isOwner = booking.getTurf() != null && booking.getTurf().getOwner() != null
                && booking.getTurf().getOwner().getUser().getId().equals(requestingUserId);
        if (!isAdmin && !booking.getUser().getId().equals(requestingUserId) && !isOwner) {
            throw new ApiException("You do not have access to this payment receipt", HttpStatus.FORBIDDEN);
        }
        return buildReceiptDto(booking);
    }

    @Transactional(readOnly = true)
    public List<PaymentException> listPaymentExceptions(String status) {
        if (status != null && !status.isBlank()) {
            return paymentExceptionRepository.findByStatusOrderByCreatedAtDesc(status.trim().toUpperCase());
        }
        return paymentExceptionRepository.findAllByOrderByCreatedAtDesc();
    }

    @Transactional
    public PaymentException resolvePaymentException(UUID id, ResolvePaymentExceptionRequest request, String resolvedBy) {
        PaymentException ex = paymentExceptionRepository.findById(id)
                .orElseThrow(() -> new ApiException("Payment exception not found", HttpStatus.NOT_FOUND));
        if (!"OPEN".equalsIgnoreCase(ex.getStatus())) {
            throw new ApiException("Payment exception is already resolved", HttpStatus.CONFLICT);
        }
        ex.setStatus(request.getStatus().toUpperCase());
        ex.setResolutionNotes(request.getResolutionNotes());
        ex.setResolvedBy(resolvedBy);
        ex.setResolvedAt(timeProvider.nowDateTime());
        return paymentExceptionRepository.save(ex);
    }

    private void validateCapturedPayment(Transaction transaction, JSONObject payment, String paymentId) {
        if (paymentId == null || paymentId.isBlank()
                || !"captured".equals(payment.optString("status"))
                || !"INR".equals(payment.optString("currency"))
                || !transaction.getGatewayOrderId().equals(payment.optString("order_id"))
                || transaction.getAmount().movePointRight(2).longValueExact() != payment.optLong("amount", -1)) {
            throw new ApiException("Captured payment does not match order", HttpStatus.CONFLICT);
        }
    }

    private void processSuccessfulPayment(Transaction transaction, String paymentId, String signature, boolean fromWebhookOrReconcile) {
        LocalDateTime now = timeProvider.nowDateTime();

        // Record captured gateway payment immediately so we never lose audit trail even on late capture
        transaction.setGatewayPaymentId(paymentId);
        transaction.setGatewaySignature(signature);
        transaction.setStatus(TransactionStatus.SUCCESS);
        transactionRepository.save(transaction);

        if (transaction.getTransactionType() == TransactionType.WALLET_TOPUP) {
            TopUpRequest topUpRequest = new TopUpRequest();
            topUpRequest.setAmount(transaction.getAmount());
            topUpRequest.setTransactionReference(paymentId);
            walletService.addFunds(transaction.getUser().getId(), topUpRequest);

            notificationService.sendPushNotification(transaction.getUser().getFcmToken(),
                    "Wallet Recharged", "₹" + transaction.getAmount() + " added to your wallet.");
            return;
        }

        if (transaction.getTransactionType() == TransactionType.OWNER_SUBSCRIPTION) {
            turfOwnerRepository.findByUserId(transaction.getUser().getId()).ifPresent(owner -> {
                LocalDateTime newExpiry = now.plusDays(30);
                if (owner.getSubscriptionExpiresAt() != null && owner.getSubscriptionExpiresAt().isAfter(now)) {
                    newExpiry = owner.getSubscriptionExpiresAt().plusDays(30);
                }
                owner.setSubscriptionExpiresAt(newExpiry);
                owner.setSubscriptionStatus("ACTIVE");
                turfOwnerRepository.save(owner);
            });
            return;
        }

        if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT && transaction.getBooking() != null) {
            Booking booking = bookingRepository.findByIdForUpdate(transaction.getBooking().getId())
                    .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

            if (booking.getBookingStatus() == BookingStatus.CONFIRMED && booking.getPaymentStatus() == PaymentStatus.PAID) {
                return; // Idempotent
            }

            boolean isLateOrExpired = booking.getBookingStatus() == BookingStatus.EXPIRED
                    || booking.getBookingStatus() == BookingStatus.CANCELLED
                    || booking.isReservationExpired(now);

            if (isLateOrExpired || booking.getBookingStatus() != BookingStatus.PENDING) {
                // Late payment captured after reservation expiry or cancellation:
                // Persist payment exception for automatic/admin refund without losing captured funds!
                if (!paymentExceptionRepository.existsByGatewayPaymentIdAndExceptionType(paymentId, "LATE_PAYMENT_AFTER_EXPIRY")) {
                    paymentExceptionRepository.save(PaymentException.builder()
                            .booking(booking)
                            .transaction(transaction)
                            .gatewayOrderId(transaction.getGatewayOrderId())
                            .gatewayPaymentId(paymentId)
                            .amount(transaction.getAmount())
                            .exceptionType("LATE_PAYMENT_AFTER_EXPIRY")
                            .status("OPEN")
                            .resolutionNotes("Captured payment arrived after booking reservation ended ("
                                    + booking.getBookingStatus() + "). Requires refund/reconciliation.")
                            .build());
                }
                log.error("Late captured payment recorded in payment_exceptions: orderId={}, paymentId={}, bookingStatus={}",
                        transaction.getGatewayOrderId(), paymentId, booking.getBookingStatus());
                if (!fromWebhookOrReconcile) {
                    throw new ApiException("Reservation expired before payment confirmation; captured payment logged for refund/reconciliation", HttpStatus.CONFLICT);
                }
                return;
            }

            booking.setPaymentStatus(PaymentStatus.PAID);
            booking.setBookingStatus(BookingStatus.CONFIRMED);
            booking.setReservedUntil(null);
            bookingRepository.save(booking);

            notificationService.sendPushNotification(transaction.getUser().getFcmToken(),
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
                        booking.getFinalAmount() != null ? booking.getFinalAmount().doubleValue() : 0
                );
            } catch (Exception e) {
                log.error("Failed to send booking confirmation email: {}", e.getMessage());
            }
        }
    }

    private void processFailedPayment(Transaction transaction, String paymentId, String error) {
        transaction.setStatus(TransactionStatus.FAILED);
        if (paymentId != null && !paymentId.isBlank()) {
            transaction.setGatewayPaymentId(paymentId);
        }
        transaction.setError(error);
        transactionRepository.save(transaction);

        if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT && transaction.getBooking() != null) {
            Booking booking = bookingRepository.findByIdForUpdate(transaction.getBooking().getId()).orElse(null);
            if (booking != null && booking.getBookingStatus() == BookingStatus.PENDING) {
                booking.setPaymentStatus(PaymentStatus.FAILED);
                bookingRepository.save(booking);
            }
        }
    }

    private PaymentReceiptDto buildReceiptDto(Booking booking) {
        Transaction tx = transactionRepository
                .findFirstByBookingIdAndStatusAndTransactionTypeOrderByCreatedAtDesc(
                        booking.getId(), TransactionStatus.SUCCESS, TransactionType.BOOKING_PAYMENT)
                .or(() -> transactionRepository.findFirstByBookingIdAndTransactionTypeOrderByCreatedAtDesc(
                        booking.getId(), TransactionType.BOOKING_PAYMENT))
                .orElse(null);

        return PaymentReceiptDto.builder()
                .bookingId(booking.getId())
                .transactionId(tx != null ? tx.getId() : null)
                .turfName(booking.getTurf() != null ? booking.getTurf().getName() : "Turf")
                .bookingDate(booking.getBookingDate())
                .startTime(booking.getStartTime())
                .endTime(booking.getEndTime())
                .amountPaid(tx != null ? tx.getAmount() : booking.getFinalAmount())
                .currency("INR")
                .paymentMethod(booking.getPaymentMethod())
                .paymentStatus(booking.getPaymentStatus())
                .bookingStatus(booking.getBookingStatus())
                .gatewayOrderId(tx != null ? tx.getGatewayOrderId() : null)
                .gatewayPaymentId(tx != null ? tx.getGatewayPaymentId() : null)
                .paidAt(tx != null && tx.getStatus() == TransactionStatus.SUCCESS ? tx.getUpdatedAt() : null)
                .receiptNumber("RCPT-" + booking.getId().toString().substring(0, 8).toUpperCase())
                .build();
    }

    private String sha256Hex(String input) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] digest = md.digest(input.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (Exception e) {
            return UUID.randomUUID().toString();
        }
    }
}
