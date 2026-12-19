package com.solapur.turf.refund;

import com.razorpay.RazorpayClient;
import com.razorpay.RazorpayException;
import com.solapur.turf.admin.AuditLogService;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.PageResponse;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.CashfreeApiClient;
import com.solapur.turf.payment.CashfreeEasySplitService;
import com.solapur.turf.payment.PaymentService;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.Transaction;
import com.solapur.turf.payment.TransactionRepository;
import com.solapur.turf.payment.TransactionStatus;
import com.solapur.turf.payment.TransactionType;
import com.solapur.turf.refund.RefundController.ProcessRefundRequest;
import com.solapur.turf.refund.RefundController.RefundRequest;
import com.solapur.turf.wallet.WalletService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.json.JSONObject;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class RefundService {

    private final RefundRepository refundRepository;
    private final BookingRepository bookingRepository;
    private final TransactionRepository transactionRepository;
    private final WalletService walletService;
    private final AuditLogService auditLogService;
    private final RazorpayClient razorpayClient;
    private final CashfreeApiClient cashfreeApiClient;
    private final CashfreeEasySplitService cashfreeEasySplitService;
    private final TimeProvider timeProvider;

    @Value("${razorpay.key.id:}")
    private String razorpayKeyId;

    @Transactional(readOnly = true)
    public PageResponse<RefundDto> getUserRefunds(UUID userId, int page, int limit, String status) {
        Pageable pageable = PageRequest.of(Math.max(0, page - 1), Math.max(1, limit),
                Sort.by(Sort.Direction.DESC, "requestedAt"));

        Specification<Refund> spec = (root, query, cb) -> cb.equal(root.get("user").get("id"), userId);
        if (status != null && !status.isBlank()) {
            try {
                RefundStatus refundStatus = RefundStatus.valueOf(status.trim().toUpperCase());
                spec = spec.and((root, query, cb) -> cb.equal(root.get("status"), refundStatus));
            } catch (IllegalArgumentException e) {
                return new PageResponse<>(Page.empty(pageable));
            }
        }

        Page<Refund> refundPage = refundRepository.findAll(spec, pageable);
        return new PageResponse<>(refundPage.map(this::mapToDto));
    }

    @Transactional(readOnly = true)
    public List<RefundDto> getRefundsByBooking(UUID bookingId, UUID requestingUserId, boolean isAdmin) {
        Booking booking = bookingRepository.findById(bookingId)
                .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

        boolean isCustomer = booking.getUser().getId().equals(requestingUserId);
        boolean isOwner = booking.getTurf().getOwner() != null
                && booking.getTurf().getOwner().getUser().getId().equals(requestingUserId);

        if (!isAdmin && !isCustomer && !isOwner) {
            throw new ApiException("You do not have permission to view refunds for this booking", HttpStatus.FORBIDDEN);
        }

        return refundRepository.findByBookingId(bookingId).stream().map(this::mapToDto).toList();
    }

    /**
     * Computes eligible refund amount based on business timezone cancellation policy
     * and caps it strictly to verified captured/paid funds minus previously committed refunds.
     */
    @Transactional(readOnly = true)
    public BigDecimal calculateCancellationRefundAmount(Booking booking) {
        BigDecimal paidCap = resolvePaidAmountCap(booking);
        if (paidCap.compareTo(BigDecimal.ZERO) <= 0) {
            return BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
        }

        LocalDateTime now = timeProvider.nowDateTime();
        LocalDateTime bookingDateTime = LocalDateTime.of(booking.getBookingDate(), booking.getStartTime());
        long hoursUntilSlot = Duration.between(now, bookingDateTime).toHours();

        BigDecimal rate;
        if (hoursUntilSlot >= 48) {
            rate = BigDecimal.ONE;
        } else if (hoursUntilSlot >= 24) {
            rate = new BigDecimal("0.50");
        } else if (hoursUntilSlot >= 2) {
            rate = new BigDecimal("0.25");
        } else {
            return BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
        }

        BigDecimal policyAmount = paidCap.multiply(rate).setScale(2, RoundingMode.HALF_UP);
        BigDecimal alreadyCommitted = safeAmount(refundRepository.sumCommittedRefundsByBookingId(booking.getId()));
        BigDecimal remaining = paidCap.subtract(alreadyCommitted).max(BigDecimal.ZERO);
        return policyAmount.min(remaining).setScale(2, RoundingMode.HALF_UP);
    }

    /**
     * Owner-initiated cancellations issue a full 100% refund of remaining captured funds.
     */
    @Transactional(readOnly = true)
    public BigDecimal calculateOwnerCancellationRefundAmount(Booking booking) {
        BigDecimal paidCap = resolvePaidAmountCap(booking);
        if (paidCap.compareTo(BigDecimal.ZERO) <= 0) {
            return BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
        }
        BigDecimal alreadyCommitted = safeAmount(refundRepository.sumCommittedRefundsByBookingId(booking.getId()));
        return paidCap.subtract(alreadyCommitted).max(BigDecimal.ZERO).setScale(2, RoundingMode.HALF_UP);
    }

    /**
     * Creates and immediately executes (or queues) a durable cancellation refund inside BookingService.cancelBooking.
     */
    @Transactional
    public RefundDto initiateCancellationRefund(Booking booking, BigDecimal refundAmount, String preferredMethod,
                                                String reason, String actorUserId) {
        if (refundAmount == null || refundAmount.compareTo(BigDecimal.ZERO) <= 0) {
            return null;
        }

        String idempotencyKey = "CANCEL-" + booking.getId();
        Optional<Refund> existing = refundRepository.findByIdempotencyKey(idempotencyKey);
        if (existing.isPresent()) {
            return mapToDto(existing.get());
        }

        BigDecimal paidCap = resolvePaidAmountCap(booking);
        BigDecimal committed = safeAmount(refundRepository.sumCommittedRefundsByBookingId(booking.getId()));
        if (committed.add(refundAmount).compareTo(paidCap) > 0) {
            throw new ApiException("Refund exceeds remaining refundable paid balance", HttpStatus.CONFLICT);
        }

        Optional<Transaction> capturedTx = findCapturedBookingTransaction(booking.getId());
        String method = normalizeRefundMethod(preferredMethod, capturedTx.isPresent());
        BigDecimal normalizedAmount = refundAmount.setScale(2, RoundingMode.HALF_UP);
        String refundType = normalizedAmount.compareTo(paidCap) >= 0 ? "FULL" : "PARTIAL";

        Refund refund = Refund.builder()
                .booking(booking)
                .user(booking.getUser())
                .originalAmount(paidCap)
                .requestedAmount(normalizedAmount)
                .approvedAmount(normalizedAmount)
                .refundMethod(method)
                .refundType(refundType)
                .provider(capturedTx.map(Transaction::getProvider).orElse("RAZORPAY"))
                .status(RefundStatus.APPROVED)
                .reason(reason != null ? reason : "Booking cancelled")
                .requestedAt(timeProvider.nowDateTime())
                .processedBy(actorUserId)
                .idempotencyKey(idempotencyKey)
                .build();

        refund = refundRepository.save(refund);
        executeRefundPayout(refund, normalizedAmount, capturedTx.orElse(null));
        refund = refundRepository.save(refund);

        if (refund.getStatus() == RefundStatus.PROCESSED) {
            booking.setPaymentStatus(PaymentStatus.REFUNDED);
        }

        auditRefundAction(booking.getUser().getId(), actorUserId, "REFUND_CANCEL_INITIATED", refund,
                "method=" + method + ", amount=" + normalizedAmount + ", status=" + refund.getStatus());

        return mapToDto(refund);
    }

    @Transactional
    public RefundDto adminInitiateBookingRefund(UUID bookingId, BigDecimal requestedAmount,
                                                String reason, String actorUserId) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

        BigDecimal paidCap = resolvePaidAmountCap(booking);
        if (paidCap.compareTo(BigDecimal.ZERO) <= 0) {
            throw new ApiException("No paid funds available to refund for this booking", HttpStatus.BAD_REQUEST);
        }

        BigDecimal committed = safeAmount(refundRepository.sumCommittedRefundsByBookingId(booking.getId()));
        BigDecimal remaining = paidCap.subtract(committed).max(BigDecimal.ZERO);
        BigDecimal refundAmount = (requestedAmount != null ? requestedAmount : remaining).setScale(2, RoundingMode.HALF_UP);

        if (refundAmount.compareTo(BigDecimal.ZERO) <= 0 || refundAmount.compareTo(remaining) > 0) {
            throw new ApiException("Refund amount exceeds remaining captured balance (" + remaining + ")", HttpStatus.BAD_REQUEST);
        }

        Optional<Transaction> capturedTx = findCapturedBookingTransaction(booking.getId());
        String method = normalizeRefundMethod(null, capturedTx.isPresent());
        String refundType = refundAmount.compareTo(paidCap) >= 0 ? "FULL" : "PARTIAL";

        Refund refund = Refund.builder()
                .booking(booking)
                .user(booking.getUser())
                .originalAmount(paidCap)
                .requestedAmount(refundAmount)
                .approvedAmount(refundAmount)
                .refundMethod(method)
                .refundType(refundType)
                .provider(capturedTx.map(Transaction::getProvider).orElse("RAZORPAY"))
                .status(RefundStatus.APPROVED)
                .reason(reason != null && !reason.isBlank() ? reason : "Admin initiated refund")
                .requestedAt(timeProvider.nowDateTime())
                .processedBy(actorUserId)
                .idempotencyKey("ADMIN-" + booking.getId() + "-" + UUID.randomUUID().toString().substring(0, 8))
                .build();

        refund = refundRepository.save(refund);
        executeRefundPayout(refund, refundAmount, capturedTx.orElse(null));
        refund = refundRepository.save(refund);

        if (refund.getStatus() == RefundStatus.PROCESSED) {
            BigDecimal totalProcessed = safeAmount(refundRepository.sumProcessedByBookingId(booking.getId()));
            if (totalProcessed.compareTo(paidCap) >= 0) {
                booking.setPaymentStatus(PaymentStatus.REFUNDED);
            }
            if (booking.getBookingStatus() != BookingStatus.COMPLETED && booking.getBookingStatus() != BookingStatus.CANCELLED) {
                booking.setBookingStatus(BookingStatus.CANCELLED);
                booking.setCancellationReason(refund.getReason());
                booking.setCancellationTime(timeProvider.nowDateTime());
            }
            booking.setRefundAmount(totalProcessed);
            bookingRepository.save(booking);
        }

        auditRefundAction(booking.getUser().getId(), actorUserId, "ADMIN_BOOKING_REFUND", refund,
                "method=" + method + ", amount=" + refundAmount + ", status=" + refund.getStatus());
        return mapToDto(refund);
    }

    @Transactional
    public RefundDto requestRefund(UUID userId, RefundRequest request, String idempotencyKey) {
        if (idempotencyKey != null && !idempotencyKey.isBlank()) {
            Optional<Refund> existingByKey = refundRepository.findByIdempotencyKey(idempotencyKey.trim());
            if (existingByKey.isPresent()) {
                Refund found = existingByKey.get();
                if (!found.getUser().getId().equals(userId)) {
                    throw new ApiException("Idempotency key belongs to another user", HttpStatus.FORBIDDEN);
                }
                return mapToDto(found);
            }
        }

        Booking booking = bookingRepository.findByIdForUpdate(request.getBookingId())
                .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

        if (!booking.getUser().getId().equals(userId)) {
            throw new ApiException("You can only request refunds for your own bookings", HttpStatus.FORBIDDEN);
        }

        validateRefundEligibility(booking);

        List<Refund> existingRefunds = refundRepository.findByBookingId(request.getBookingId());
        boolean hasOpenRefund = existingRefunds.stream()
                .anyMatch(r -> r.getStatus() == RefundStatus.REQUESTED
                        || r.getStatus() == RefundStatus.PENDING
                        || r.getStatus() == RefundStatus.APPROVED);
        if (hasOpenRefund) {
            throw new ApiException("An active refund request already exists for this booking", HttpStatus.CONFLICT);
        }

        BigDecimal paidCap = resolvePaidAmountCap(booking);
        BigDecimal committed = safeAmount(refundRepository.sumCommittedRefundsByBookingId(booking.getId()));
        BigDecimal remainingPaid = paidCap.subtract(committed).max(BigDecimal.ZERO);
        if (remainingPaid.compareTo(BigDecimal.ZERO) <= 0) {
            throw new ApiException("Booking has already been fully refunded", HttpStatus.CONFLICT);
        }

        Optional<Transaction> capturedTx = findCapturedBookingTransaction(booking.getId());
        String method = request.getRefundMethod() != null && !request.getRefundMethod().isBlank()
                ? request.getRefundMethod().trim().toUpperCase()
                : (capturedTx.isPresent() ? "ORIGINAL_PAYMENT" : "WALLET");

        if (!"ORIGINAL_PAYMENT".equals(method) && !"WALLET".equals(method)) {
            throw new ApiException("Refund method must be ORIGINAL_PAYMENT or WALLET", HttpStatus.BAD_REQUEST);
        }
        if ("ORIGINAL_PAYMENT".equals(method) && (capturedTx.isEmpty() || capturedTx.get().getGatewayPaymentId() == null)) {
            throw new ApiException("No captured online gateway payment found for ORIGINAL_PAYMENT refund", HttpStatus.BAD_REQUEST);
        }

        BigDecimal maxPolicyRemaining = booking.getRefundAmount() != null
                ? booking.getRefundAmount().min(remainingPaid)
                : calculateCancellationRefundAmount(booking).min(remainingPaid);

        BigDecimal requestedAmount = request.getRequestedAmount() != null
                ? request.getRequestedAmount().setScale(2, RoundingMode.HALF_UP)
                : maxPolicyRemaining;

        if (requestedAmount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new ApiException("Refund amount must be greater than zero", HttpStatus.BAD_REQUEST);
        }
        if (requestedAmount.compareTo(remainingPaid) > 0) {
            throw new ApiException("Requested refund exceeds remaining captured payment", HttpStatus.BAD_REQUEST);
        }
        if (maxPolicyRemaining.compareTo(BigDecimal.ZERO) > 0 && requestedAmount.compareTo(maxPolicyRemaining) > 0) {
            throw new ApiException("Refund exceeds policy eligible amount", HttpStatus.BAD_REQUEST);
        }

        String refundType = requestedAmount.compareTo(paidCap) >= 0 ? "FULL" : "PARTIAL";

        Refund refund = Refund.builder()
                .booking(booking)
                .user(booking.getUser())
                .originalAmount(paidCap)
                .requestedAmount(requestedAmount)
                .refundMethod(method)
                .refundType(refundType)
                .provider(findCapturedBookingTransaction(booking.getId()).map(Transaction::getProvider).orElse("RAZORPAY"))
                .status(RefundStatus.REQUESTED)
                .reason(request.getReason())
                .requestedAt(timeProvider.nowDateTime())
                .idempotencyKey(idempotencyKey != null && !idempotencyKey.isBlank() ? idempotencyKey.trim() : null)
                .build();

        Refund saved = refundRepository.save(refund);
        auditRefundAction(userId, userId.toString(), "REFUND_REQUESTED", saved,
                "method=" + method + ", amount=" + requestedAmount);
        return mapToDto(saved);
    }

    @Transactional
    public RefundDto processRefund(UUID refundId, ProcessRefundRequest request) {
        Refund refund = refundRepository.findByIdForUpdate(refundId)
                .orElseThrow(() -> new ApiException("Refund not found", HttpStatus.NOT_FOUND));

        if (refund.getStatus() != RefundStatus.REQUESTED
                && refund.getStatus() != RefundStatus.PENDING
                && refund.getStatus() != RefundStatus.FAILED) {
            throw new ApiException("Refund cannot be processed in current status: " + refund.getStatus(), HttpStatus.BAD_REQUEST);
        }

        if ("APPROVE".equalsIgnoreCase(request.getAction())) {
            Booking booking = bookingRepository.findByIdForUpdate(refund.getBooking().getId())
                    .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));

            BigDecimal approvedAmount = request.getApprovedAmount() != null
                    ? request.getApprovedAmount().setScale(2, RoundingMode.HALF_UP)
                    : refund.getRequestedAmount();

            BigDecimal paidCap = resolvePaidAmountCap(booking);
            BigDecimal alreadyCommitted = safeAmount(refundRepository.sumCommittedRefundsByBookingId(booking.getId()));
            BigDecimal remainingCap = paidCap.subtract(alreadyCommitted).max(BigDecimal.ZERO);

            if (approvedAmount.signum() <= 0
                    || approvedAmount.compareTo(refund.getRequestedAmount()) > 0
                    || approvedAmount.compareTo(remainingCap) > 0) {
                throw new ApiException("Approved amount exceeds requested or remaining captured balance", HttpStatus.BAD_REQUEST);
            }

            refund.setStatus(RefundStatus.APPROVED);
            refund.setApprovedAmount(approvedAmount);
            refund.setProcessedAt(timeProvider.nowDateTime());
            refund.setProcessedBy(request.getProcessedBy());
            refund.setNotes(request.getNotes());
            refund.setRefundType(approvedAmount.compareTo(paidCap) >= 0 ? "FULL" : "PARTIAL");
            refund = refundRepository.save(refund);

            Transaction capturedTx = findCapturedBookingTransaction(booking.getId()).orElse(null);
            executeRefundPayout(refund, approvedAmount, capturedTx);

            if (refund.getStatus() == RefundStatus.PROCESSED) {
                BigDecimal totalProcessed = safeAmount(refundRepository.sumProcessedByBookingId(booking.getId()));
                if (totalProcessed.compareTo(paidCap) >= 0) {
                    booking.setPaymentStatus(PaymentStatus.REFUNDED);
                    bookingRepository.save(booking);
                }
            }

            auditRefundAction(booking.getUser().getId(), request.getProcessedBy(), "REFUND_APPROVED", refund,
                    "amount=" + approvedAmount + ", gatewayStatus=" + refund.getGatewayStatus());
        } else if ("REJECT".equalsIgnoreCase(request.getAction())) {
            refund.setStatus(RefundStatus.REJECTED);
            refund.setRejectionReason(request.getNotes());
            refund.setProcessedAt(timeProvider.nowDateTime());
            refund.setProcessedBy(request.getProcessedBy());
            auditRefundAction(refund.getUser().getId(), request.getProcessedBy(), "REFUND_REJECTED", refund,
                    request.getNotes());
        } else {
            throw new ApiException("Invalid action. Use APPROVE or REJECT", HttpStatus.BAD_REQUEST);
        }

        return mapToDto(refundRepository.save(refund));
    }

    @Transactional
    public RefundDto reconcileRefund(UUID refundId) {
        Refund refund = refundRepository.findByIdForUpdate(refundId)
                .orElseThrow(() -> new ApiException("Refund not found", HttpStatus.NOT_FOUND));

        if (!"ORIGINAL_PAYMENT".equalsIgnoreCase(refund.getRefundMethod())
                || refund.getGatewayRefundId() == null || refund.getGatewayRefundId().isBlank()) {
            return mapToDto(refund);
        }
        if ("CASHFREE".equalsIgnoreCase(refund.getProvider())) {
            Optional<Transaction> captured = findCapturedBookingTransaction(refund.getBooking().getId());
            if (captured.isEmpty()) {
                return mapToDto(refund);
            }
            try {
                CashfreeApiClient.GatewayRefundResult gwRefund = cashfreeApiClient.fetchRefund(
                        captured.get().getGatewayOrderId(), refund.getGatewayRefundId());
                refund.setGatewayStatus(gwRefund.refundStatus());
                if ("SUCCESS".equalsIgnoreCase(gwRefund.refundStatus())) {
                    refund.setStatus(RefundStatus.PROCESSED);
                    if (refund.getProcessedAt() == null) {
                        refund.setProcessedAt(timeProvider.nowDateTime());
                    }
                    String splitState = cashfreeEasySplitService.markSplitAdjustedOnRefund(
                            refund.getBooking(),
                            safeAmount(refund.getApprovedAmount()),
                            refund.getTransactionId());
                    refund.setSplitReversalStatus(splitState);
                } else if ("CANCELLED".equalsIgnoreCase(gwRefund.refundStatus())
                        || "FAILED".equalsIgnoreCase(gwRefund.refundStatus())) {
                    refund.setStatus(RefundStatus.FAILED);
                    refund.setRejectionReason(gwRefund.statusDescription());
                } else {
                    refund.setStatus(RefundStatus.PENDING);
                }
                return mapToDto(refundRepository.save(refund));
            } catch (Exception ex) {
                log.warn("Could not reconcile Cashfree refund {}: {}", refund.getGatewayRefundId(), ex.getMessage());
                throw new ApiException("Failed to fetch Cashfree refund status", HttpStatus.BAD_GATEWAY);
            }
        }

        if (isDummyGatewayMode() || refund.getGatewayRefundId().startsWith("rfnd_test_local_")) {
            refund.setGatewayStatus("processed");
            refund.setStatus(RefundStatus.PROCESSED);
            return mapToDto(refundRepository.save(refund));
        }

        try {
            com.razorpay.Refund gatewayRefund = razorpayClient.refunds.fetch(refund.getGatewayRefundId());
            JSONObject json = gatewayRefund.toJson();
            String gwStatus = json.optString("status", "");
            refund.setGatewayStatus(gwStatus);
            if ("processed".equalsIgnoreCase(gwStatus)) {
                refund.setStatus(RefundStatus.PROCESSED);
                if (refund.getProcessedAt() == null) {
                    refund.setProcessedAt(timeProvider.nowDateTime());
                }
            } else if ("failed".equalsIgnoreCase(gwStatus)) {
                refund.setStatus(RefundStatus.FAILED);
                refund.setRejectionReason("Gateway refund failed during reconciliation");
            } else if ("pending".equalsIgnoreCase(gwStatus)) {
                refund.setStatus(RefundStatus.PENDING);
            }
            return mapToDto(refundRepository.save(refund));
        } catch (RazorpayException e) {
            log.warn("Could not reconcile Razorpay refund {}: {}", refund.getGatewayRefundId(), e.getMessage());
            throw new ApiException("Failed to fetch gateway refund status", HttpStatus.BAD_GATEWAY);
        }
    }

    @Scheduled(fixedDelayString = "${refund.reconciliation.interval-ms:300000}")
    @Transactional
    public void reconcilePendingGatewayRefunds() {
        List<Refund> pending = refundRepository.findByStatusOrderByRequestedAtDesc(
                RefundStatus.PENDING, PageRequest.of(0, 50)).getContent();
        for (Refund refund : pending) {
            if ("ORIGINAL_PAYMENT".equalsIgnoreCase(refund.getRefundMethod())
                    && refund.getGatewayRefundId() != null) {
                try {
                    reconcileRefund(refund.getId());
                } catch (Exception e) {
                    log.debug("Deferred refund reconciliation for {}: {}", refund.getId(), e.getMessage());
                }
            }
        }
    }

    @Transactional
    public RefundDto cancelRefund(UUID refundId, String reason) {
        Refund refund = refundRepository.findByIdForUpdate(refundId)
                .orElseThrow(() -> new ApiException("Refund not found", HttpStatus.NOT_FOUND));

        if (refund.getStatus() == RefundStatus.PROCESSED || refund.getStatus() == RefundStatus.CANCELLED) {
            throw new ApiException("Refund cannot be cancelled in current status", HttpStatus.BAD_REQUEST);
        }

        refund.setStatus(RefundStatus.CANCELLED);
        refund.setRejectionReason(reason);
        refund.setProcessedAt(timeProvider.nowDateTime());

        return mapToDto(refundRepository.save(refund));
    }

    @Transactional(readOnly = true)
    public PageResponse<RefundDto> getAllRefunds(int page, int limit, String status,
                                                 LocalDateTime startDate, LocalDateTime endDate) {
        Pageable pageable = PageRequest.of(Math.max(0, page - 1), Math.max(1, limit),
                Sort.by(Sort.Direction.DESC, "requestedAt"));

        Specification<Refund> spec = (root, query, cb) -> cb.conjunction();
        if (status != null && !status.isBlank()) {
            try {
                RefundStatus statusEnum = RefundStatus.valueOf(status.trim().toUpperCase());
                spec = spec.and((root, query, cb) -> cb.equal(root.get("status"), statusEnum));
            } catch (IllegalArgumentException ignored) {
                return new PageResponse<>(Page.empty(pageable));
            }
        }
        if (startDate != null) {
            spec = spec.and((root, query, cb) -> cb.greaterThanOrEqualTo(root.get("requestedAt"), startDate));
        }
        if (endDate != null) {
            spec = spec.and((root, query, cb) -> cb.lessThanOrEqualTo(root.get("requestedAt"), endDate));
        }

        Page<Refund> refundPage = refundRepository.findAll(spec, pageable);
        return new PageResponse<>(refundPage.map(this::mapToDto));
    }

    @Transactional
    public void handleGatewayRefundWebhook(String gatewayRefundId, boolean processed, String gatewayStatus) {
        if (gatewayRefundId == null || gatewayRefundId.isBlank()) {
            return;
        }
        Optional<Refund> refundOpt = refundRepository.findByGatewayRefundId(gatewayRefundId);
        if (refundOpt.isEmpty()) {
            log.warn("No refund found for gatewayRefundId={}", gatewayRefundId);
            return;
        }
        Refund refund = refundRepository.findByIdForUpdate(refundOpt.get().getId()).orElse(refundOpt.get());
        refund.setGatewayStatus(gatewayStatus != null && !gatewayStatus.isBlank()
                ? gatewayStatus : (processed ? "processed" : "failed"));
        if (processed) {
            refund.setStatus(RefundStatus.PROCESSED);
            if (refund.getProcessedAt() == null) {
                refund.setProcessedAt(timeProvider.nowDateTime());
            }
            Booking booking = bookingRepository.findByIdForUpdate(refund.getBooking().getId()).orElse(null);
            if (booking != null) {
                BigDecimal paidCap = resolvePaidAmountCap(booking);
                BigDecimal totalProcessed = safeAmount(refundRepository.sumProcessedByBookingId(booking.getId()))
                        .add(safeAmount(refund.getApprovedAmount()));
                if (totalProcessed.compareTo(paidCap) >= 0) {
                    booking.setPaymentStatus(PaymentStatus.REFUNDED);
                    bookingRepository.save(booking);
                }
            }
        } else {
            refund.setStatus(RefundStatus.FAILED);
            refund.setRejectionReason("Gateway webhook reported refund failure");
        }
        refundRepository.save(refund);
        auditRefundAction(refund.getUser().getId(), "WEBHOOK",
                processed ? "REFUND_WEBHOOK_PROCESSED" : "REFUND_WEBHOOK_FAILED",
                refund, "gatewayRefundId=" + gatewayRefundId);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> getRefundStats() {
        long requestedCount = refundRepository.countByStatus(RefundStatus.REQUESTED);
        Map<String, Object> stats = new HashMap<>();
        stats.put("totalRequested", requestedCount);
        stats.put("totalPending", refundRepository.countByStatus(RefundStatus.PENDING));
        stats.put("totalApproved", refundRepository.countByStatus(RefundStatus.APPROVED));
        stats.put("totalProcessed", refundRepository.countByStatus(RefundStatus.PROCESSED));
        stats.put("totalRejected", refundRepository.countByStatus(RefundStatus.REJECTED));
        stats.put("totalFailed", refundRepository.countByStatus(RefundStatus.FAILED));
        stats.put("totalRefundedAmount", safeAmount(refundRepository.sumProcessedRefunds()));
        stats.put("pendingRefundsCount", requestedCount);
        return stats;
    }

    private void executeRefundPayout(Refund refund, BigDecimal amount, Transaction capturedTx) {
        if ("WALLET".equalsIgnoreCase(refund.getRefundMethod())) {
            String txRef = "REF-" + refund.getId();
            walletService.creditRefund(
                    refund.getUser().getId(),
                    amount,
                    txRef,
                    "Refund for booking BK-" + refund.getBooking().getId().toString().substring(0, 8).toUpperCase());
            refund.setTransactionId(txRef);
            refund.setGatewayStatus("wallet_credited");
            refund.setStatus(RefundStatus.PROCESSED);
            refund.setProcessedAt(timeProvider.nowDateTime());
            return;
        }

        if (!"ORIGINAL_PAYMENT".equalsIgnoreCase(refund.getRefundMethod())) {
            throw new ApiException("Unsupported refund method: " + refund.getRefundMethod(), HttpStatus.BAD_REQUEST);
        }
        if (capturedTx == null || capturedTx.getGatewayPaymentId() == null || capturedTx.getGatewayPaymentId().isBlank()) {
            throw new ApiException("Missing captured gateway payment for refund", HttpStatus.CONFLICT);
        }

        if ("CASHFREE".equalsIgnoreCase(capturedTx.getProvider())) {
            String cfOrderId = capturedTx.getGatewayOrderId();
            String merchantRefundId = "cf_ref_" + refund.getId().toString().replace("-", "").substring(0, 20);
            List<CashfreeApiClient.SplitInstruction> refundSplits =
                    cashfreeEasySplitService.computeRefundSplits(refund.getBooking(), amount);
            refund.setProvider("CASHFREE");
            try {
                CashfreeApiClient.GatewayRefundResult gwRes = cashfreeApiClient.createRefund(
                        cfOrderId, merchantRefundId, amount, refund.getReason(), refundSplits, "ref-" + refund.getId());
                String gwRefundId = gwRes.cfRefundId() != null && !gwRes.cfRefundId().isBlank()
                        ? gwRes.cfRefundId() : merchantRefundId;
                refund.setGatewayRefundId(merchantRefundId);
                refund.setTransactionId(gwRefundId);
                refund.setGatewayStatus(gwRes.refundStatus());
                if ("SUCCESS".equalsIgnoreCase(gwRes.refundStatus())) {
                    refund.setStatus(RefundStatus.PROCESSED);
                    refund.setProcessedAt(timeProvider.nowDateTime());
                    if (!refundSplits.isEmpty()) {
                        String splitState = cashfreeEasySplitService.markSplitAdjustedOnRefund(
                                refund.getBooking(), amount, gwRefundId);
                        refund.setSplitReversalStatus(splitState);
                        refund.setSplitAdjustmentReference(gwRefundId);
                    } else {
                        refund.setSplitReversalStatus("NOT_APPLICABLE");
                    }
                } else if ("CANCELLED".equalsIgnoreCase(gwRes.refundStatus())
                        || "FAILED".equalsIgnoreCase(gwRes.refundStatus())) {
                    refund.setStatus(RefundStatus.FAILED);
                    refund.setRejectionReason(gwRes.statusDescription());
                    refund.setSplitReversalStatus("FAILED");
                } else {
                    refund.setStatus(RefundStatus.PENDING);
                    refund.setSplitReversalStatus(refundSplits.isEmpty() ? "NOT_APPLICABLE" : "PENDING");
                }
            } catch (Exception ex) {
                log.error("Cashfree refund call failed for refund {}: {}", refund.getId(), ex.getMessage());
                refund.setStatus(RefundStatus.FAILED);
                refund.setGatewayStatus("gateway_error");
                refund.setRejectionReason(ex.getMessage());
            }
            return;
        }

        if (isDummyGatewayMode() || capturedTx.getGatewayPaymentId().startsWith("pay_test_local_")) {
            String syntheticRefundId = "rfnd_test_local_" + refund.getId().toString().substring(0, 8);
            refund.setGatewayRefundId(syntheticRefundId);
            refund.setGatewayStatus("processed");
            refund.setTransactionId(syntheticRefundId);
            refund.setStatus(RefundStatus.PROCESSED);
            refund.setProcessedAt(timeProvider.nowDateTime());
            return;
        }

        try {
            int paise = amount.movePointRight(2).intValueExact();
            JSONObject refundReq = new JSONObject();
            refundReq.put("amount", paise);
            refundReq.put("speed", "normal");
            refundReq.put("receipt", "ref_" + refund.getId().toString().replace("-", "").substring(0, 16));
            JSONObject notes = new JSONObject();
            notes.put("bookingId", refund.getBooking().getId().toString());
            notes.put("refundId", refund.getId().toString());
            refundReq.put("notes", notes);

            com.razorpay.Refund gwRefund = razorpayClient.payments.refund(capturedTx.getGatewayPaymentId(), refundReq);
            JSONObject json = gwRefund.toJson();
            String gwId = json.optString("id");
            String gwStatus = json.optString("status", "pending");

            refund.setGatewayRefundId(gwId);
            refund.setTransactionId(gwId);
            refund.setGatewayStatus(gwStatus);
            if ("processed".equalsIgnoreCase(gwStatus)) {
                refund.setStatus(RefundStatus.PROCESSED);
                refund.setProcessedAt(timeProvider.nowDateTime());
            } else if ("failed".equalsIgnoreCase(gwStatus)) {
                refund.setStatus(RefundStatus.FAILED);
                refund.setRejectionReason("Gateway rejected refund");
            } else {
                refund.setStatus(RefundStatus.PENDING);
            }
        } catch (RazorpayException e) {
            log.error("Razorpay test refund call failed for refund {}: {}", refund.getId(), e.getMessage());
            refund.setStatus(RefundStatus.FAILED);
            refund.setGatewayStatus("gateway_error");
            refund.setRejectionReason(e.getMessage());
        }
    }

    private void validateRefundEligibility(Booking booking) {
        if (booking.getBookingStatus() != BookingStatus.CANCELLED
                && booking.getBookingStatus() != BookingStatus.COMPLETED) {
            throw new ApiException("Booking must be cancelled or completed to request refund", HttpStatus.BAD_REQUEST);
        }

        if (booking.getPaymentStatus() != PaymentStatus.PAID
                && booking.getPaymentStatus() != PaymentStatus.PARTIAL) {
            throw new ApiException("No captured payment found for this booking", HttpStatus.BAD_REQUEST);
        }
    }

    private Optional<Transaction> findCapturedBookingTransaction(UUID bookingId) {
        return transactionRepository.findFirstByBookingIdAndStatusAndTransactionTypeOrderByCreatedAtDesc(
                bookingId, TransactionStatus.SUCCESS, TransactionType.BOOKING_PAYMENT);
    }

    private BigDecimal resolvePaidAmountCap(Booking booking) {
        Optional<Transaction> captured = findCapturedBookingTransaction(booking.getId());
        if (captured.isPresent()) {
            return captured.get().getAmount().setScale(2, RoundingMode.HALF_UP);
        }
        if (booking.getPaymentStatus() == PaymentStatus.PAID && booking.getFinalAmount() != null
                && booking.getFinalAmount().compareTo(BigDecimal.ZERO) > 0) {
            return booking.getFinalAmount().setScale(2, RoundingMode.HALF_UP);
        }
        if (booking.getPaymentStatus() == PaymentStatus.PARTIAL && booking.getAdvanceAmount() != null
                && booking.getAdvanceAmount().compareTo(BigDecimal.ZERO) > 0) {
            return booking.getAdvanceAmount().setScale(2, RoundingMode.HALF_UP);
        }
        return BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
    }

    private String normalizeRefundMethod(String preferredMethod, boolean hasCapturedGatewayPayment) {
        if (preferredMethod != null && !preferredMethod.isBlank()) {
            String upper = preferredMethod.trim().toUpperCase();
            if ("ORIGINAL_PAYMENT".equals(upper) && hasCapturedGatewayPayment) {
                return "ORIGINAL_PAYMENT";
            }
            if ("WALLET".equals(upper)) {
                return "WALLET";
            }
        }
        return hasCapturedGatewayPayment ? "ORIGINAL_PAYMENT" : "WALLET";
    }

    private boolean isDummyGatewayMode() {
        return PaymentService.isSandboxKey(razorpayKeyId);
    }

    private BigDecimal safeAmount(BigDecimal value) {
        return value != null ? value : BigDecimal.ZERO;
    }

    private void auditRefundAction(UUID userId, String actor, String action, Refund refund, String details) {
        try {
            auditLogService.logAction(
                    userId,
                    actor,
                    "SYSTEM",
                    action,
                    "REFUND",
                    refund.getId(),
                    null,
                    details,
                    null,
                    null,
                    refund.getStatus() != RefundStatus.FAILED,
                    refund.getRejectionReason()
            );
        } catch (Exception e) {
            log.debug("Audit log write skipped: {}", e.getMessage());
        }
    }

    private RefundDto mapToDto(Refund refund) {
        return RefundDto.builder()
                .id(refund.getId())
                .bookingId(refund.getBooking().getId())
                .userId(refund.getUser().getId())
                .bookingReference("BK-" + refund.getBooking().getId().toString().substring(0, 8).toUpperCase())
                .userName(refund.getUser().getFullName())
                .turfName(refund.getBooking().getTurf().getName())
                .originalAmount(refund.getOriginalAmount())
                .requestedAmount(refund.getRequestedAmount())
                .approvedAmount(refund.getApprovedAmount())
                .refundMethod(refund.getRefundMethod())
                .refundType(refund.getRefundType())
                .status(refund.getStatus())
                .reason(refund.getReason())
                .rejectionReason(refund.getRejectionReason())
                .requestedAt(refund.getRequestedAt())
                .processedAt(refund.getProcessedAt())
                .processedBy(refund.getProcessedBy())
                .notes(refund.getNotes())
                .transactionId(refund.getTransactionId())
                .gatewayRefundId(refund.getGatewayRefundId())
                .gatewayStatus(refund.getGatewayStatus())
                .provider(refund.getProvider())
                .splitReversalStatus(refund.getSplitReversalStatus())
                .splitAdjustmentReference(refund.getSplitAdjustmentReference())
                .build();
    }
}
