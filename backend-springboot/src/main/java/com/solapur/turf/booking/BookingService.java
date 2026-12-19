package com.solapur.turf.booking;

import com.solapur.turf.admin.PlatformSettings;
import com.solapur.turf.admin.PlatformSettingsRepository;
import com.solapur.turf.commission.CommissionCalculationService;
import com.solapur.turf.common.BookingAlreadyExistsException;
import com.solapur.turf.common.InvalidRequestException;
import com.solapur.turf.common.PageResponse;
import com.solapur.turf.common.ResourceNotFoundException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.notification.EmailService;
import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.payment.PaymentOrder;
import com.solapur.turf.payment.PaymentOrderRepository;
import com.solapur.turf.payment.PaymentOrderRequest;
import com.solapur.turf.payment.PaymentOrderResponse;
import com.solapur.turf.payment.PaymentOrderStatus;
import com.solapur.turf.payment.PaymentProviderService;
import com.solapur.turf.payment.PaymentService;
import com.solapur.turf.payment.PaymentGatewayProvider;
import com.solapur.turf.payment.CashfreeOrderRequest;
import com.solapur.turf.payment.CashfreeOrderResponse;
import com.solapur.turf.payment.CashfreePaymentService;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.Transaction;
import com.solapur.turf.payment.TransactionRepository;
import com.solapur.turf.payment.TransactionStatus;
import com.solapur.turf.payment.TransactionType;
import com.solapur.turf.refund.RefundService;
import com.solapur.turf.turf.AvailabilitySlot;
import com.solapur.turf.turf.AvailabilitySlotRepository;
import com.solapur.turf.turf.DynamicPricingRule;
import com.solapur.turf.turf.DynamicPricingRuleRepository;
import com.solapur.turf.turf.SlotService;
import com.solapur.turf.turf.SlotStatus;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingDto;
import com.solapur.turf.turf.TurfListingRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.TurfService;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserDto;
import com.solapur.turf.user.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.TreeMap;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class BookingService {

    private final BookingRepository bookingRepository;
    private final TurfService turfService;
    private final UserRepository userRepository;
    private final TurfListingRepository turfListingRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final AvailabilitySlotRepository availabilitySlotRepository;
    private final DynamicPricingRuleRepository dynamicPricingRuleRepository;
    private final TransactionRepository transactionRepository;
    private final PaymentService paymentService;
    private final RefundService refundService;
    private final CouponRepository couponRepository;
    private final EmailService emailService;
    private final PlatformSettingsRepository settingsRepository;
    private final CommissionCalculationService commissionCalculationService;
    private final PaymentProviderService paymentProviderService;
    private final CashfreePaymentService cashfreePaymentService;
    private final PaymentOrderRepository paymentOrderRepository;
    private final TimeProvider timeProvider;

    @Value("${booking.reservation.expiry-minutes:10}")
    private int reservationExpiryMinutes;

    // ─── Queries ─────────────────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public PageResponse<BookingDto> getUserBookings(UUID userId, int page, int limit) {
        Pageable customerPageable = PageRequest.of(Math.max(0, page - 1), Math.max(1, limit));
        return new PageResponse<>(
                bookingRepository.findByUserIdOrderedForCustomer(userId, customerPageable)
                        .map(this::mapToDto));
    }

    @Transactional(readOnly = true)
    public PageResponse<BookingDto> getOwnerBookings(UUID userId, int page, int limit) {
        TurfOwner owner = turfOwnerRepository.findByUserId(userId).orElse(null);
        if (owner == null) {
            return new PageResponse<>(Page.empty());
        }
        return new PageResponse<>(bookingRepository.findByTurfOwnerId(owner.getId(), paged(page, limit))
                .map(this::mapToDto));
    }

    @Transactional(readOnly = true)
    public PageResponse<BookingDto> getAllBookings(int page, int limit) {
        return new PageResponse<>(bookingRepository.findAll(paged(page, limit)).map(this::mapToDto));
    }

    @Transactional(readOnly = true)
    public BookingDto getBookingById(UUID bookingId, UUID requestingUserId) {
        Booking booking = bookingRepository.findById(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));

        boolean isOwner = booking.getTurf().getOwner() != null
                && booking.getTurf().getOwner().getUser().getId().equals(requestingUserId);
        boolean isCustomer = booking.getUser().getId().equals(requestingUserId);
        if (!isOwner && !isCustomer) {
            throw new InvalidRequestException("You do not have access to this booking");
        }
        return mapToDto(booking);
    }

    @Transactional(readOnly = true)
    public BookingQuoteResponse quoteBooking(BookingQuoteRequest request) {
        if (!request.getStartTime().isBefore(request.getEndTime())) {
            throw new InvalidRequestException("Start time must be strictly before end time");
        }
        TurfListing turf = turfListingRepository.findById(request.getTurfId())
                .orElseThrow(() -> new ResourceNotFoundException("Turf", "id", request.getTurfId()));

        validateScheduleWindow(turf, request.getBookingDate(), request.getStartTime(), request.getEndTime());

        PriceBreakdown breakdown = calculatePriceBreakdown(
                turf, request.getBookingDate(), request.getStartTime(), request.getEndTime());

        return BookingQuoteResponse.builder()
                .turfId(turf.getId())
                .turfName(turf.getName())
                .bookingDate(request.getBookingDate())
                .startTime(request.getStartTime())
                .endTime(request.getEndTime())
                .durationHours(breakdown.durationHours())
                .baseAmount(breakdown.baseAmount())
                .dynamicSurcharge(breakdown.surcharge())
                .totalPayable(breakdown.finalAmount())
                .currency("INR")
                .reservationExpiryMinutes(reservationExpiryMinutes)
                .build();
    }

    // ─── Create (100% Online Payment + Reservation TTL + Overlap Lock) ──────

    @Transactional
    public BookingDto createBooking(UUID userId, CreateBookingRequest request, String headerIdempotencyKey) {
        PaymentMethod requestedMethod = request.getPaymentMethod() != null
                ? request.getPaymentMethod()
                : PaymentMethod.FULL_ONLINE;

        if (requestedMethod != PaymentMethod.FULL_ONLINE && requestedMethod != PaymentMethod.ONLINE) {
            throw new InvalidRequestException(
                    "Only 100% online payment (FULL_ONLINE) is accepted for new bookings");
        }

        String idempotencyKey = (headerIdempotencyKey != null && !headerIdempotencyKey.isBlank())
                ? headerIdempotencyKey.trim()
                : (request.getIdempotencyKey() != null && !request.getIdempotencyKey().isBlank()
                        ? request.getIdempotencyKey().trim()
                        : null);

        if (idempotencyKey != null) {
            Optional<Booking> existing = bookingRepository.findByUserIdAndIdempotencyKey(userId, idempotencyKey);
            if (existing.isPresent()) {
                BookingDto dto = mapToDto(existing.get());
                attachExistingOrderId(existing.get(), dto);
                return dto;
            }
        }

        if (request.getStartTime() == null || request.getEndTime() == null
                || !request.getStartTime().isBefore(request.getEndTime())) {
            throw new InvalidRequestException("Start time must be strictly before end time");
        }

        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResourceNotFoundException("User", "id", userId));
        TurfListing turf = turfListingRepository.findByIdForUpdate(request.getTurfId())
                .orElseThrow(() -> new ResourceNotFoundException("Turf", "id", request.getTurfId()));

        if (!turf.isActive()) {
            throw new InvalidRequestException("This turf is currently inactive");
        }
        if (turf.getOwner() != null && !isOwnerSubscriptionValid(turf.getOwner())) {
            throw new InvalidRequestException(
                    "This turf is currently unavailable for bookings due to owner subscription expiration");
        }

        validateScheduleWindow(turf, request.getBookingDate(), request.getStartTime(), request.getEndTime());

        PlatformSettings settings = settingsRepository.getSettings();
        int maxBookings = (settings != null && settings.getMaxBookingsPerUser() != null && settings.getMaxBookingsPerUser() > 0)
                ? settings.getMaxBookingsPerUser()
                : 5;
        long activeCount = bookingRepository.countActiveUpcomingByUser(userId, timeProvider.today());
        if (activeCount >= maxBookings) {
            throw new InvalidRequestException("Maximum active booking limit (" + maxBookings + ") reached");
        }

        // Check blocked / maintenance slots defined by owner
        List<AvailabilitySlot> explicitSlots = availabilitySlotRepository.findByTurfIdAndDate(
                turf.getId(), request.getBookingDate());
        for (AvailabilitySlot slot : explicitSlots) {
            if ((slot.getStatus() == SlotStatus.BLOCKED || slot.getStatus() == SlotStatus.MAINTENANCE)
                    && isOverlapping(request.getStartTime(), request.getEndTime(), slot.getStartTime(), slot.getEndTime())) {
                throw new BookingAlreadyExistsException("Selected time slot is blocked or under maintenance");
            }
        }

        // Acquire row locks on active bookings for this turf + date
        LocalDateTime now = timeProvider.nowDateTime();
        List<Booking> dayBookings = bookingRepository.findByTurfIdAndDateForUpdate(
                turf.getId(), request.getBookingDate());

        boolean expiredAny = false;
        for (Booking existing : dayBookings) {
            if (existing.isReservationExpired(now) && !hasCapturedPayment(existing.getId())) {
                existing.setBookingStatus(BookingStatus.EXPIRED);
                existing.setExpiredAt(now);
                bookingRepository.save(existing);
                expiredAny = true;
                continue;
            }
            if (isOverlapping(request.getStartTime(), request.getEndTime(),
                    existing.getStartTime(), existing.getEndTime())) {
                throw new BookingAlreadyExistsException("Slot overlaps an existing active reservation or booking");
            }
        }
        if (expiredAny) {
            bookingRepository.flush();
        }

        PriceBreakdown breakdown = calculatePriceBreakdown(
                turf, request.getBookingDate(), request.getStartTime(), request.getEndTime());
        BigDecimal totalBeforeDiscount = breakdown.finalAmount();
        if (totalBeforeDiscount.compareTo(BigDecimal.ONE) < 0) {
            throw new InvalidRequestException("Calculated booking amount must be at least ₹1");
        }

        Coupon appliedCoupon = null;
        BigDecimal discountAmount = BigDecimal.ZERO;
        if (request.getCouponCode() != null && !request.getCouponCode().isBlank()) {
            String normalizedCode = request.getCouponCode().trim();
            appliedCoupon = couponRepository.findByCodeIgnoreCaseAndIsActiveTrue(normalizedCode)
                    .orElseThrow(() -> new InvalidRequestException("Invalid or inactive coupon code"));
            if ((appliedCoupon.getValidFrom() != null && now.isBefore(appliedCoupon.getValidFrom()))
                    || (appliedCoupon.getValidUntil() != null && now.isAfter(appliedCoupon.getValidUntil()))) {
                throw new InvalidRequestException("Coupon is expired or not yet active");
            }
            if (appliedCoupon.getUsageLimit() != null && appliedCoupon.getTimesUsed() >= appliedCoupon.getUsageLimit()) {
                throw new InvalidRequestException("Coupon usage limit reached");
            }
            if (appliedCoupon.getMinAmount() != null && totalBeforeDiscount.compareTo(appliedCoupon.getMinAmount()) < 0) {
                throw new InvalidRequestException("Minimum booking amount for coupon is ₹" + appliedCoupon.getMinAmount());
            }
            if (appliedCoupon.getDiscountType() == DiscountType.PERCENTAGE) {
                discountAmount = totalBeforeDiscount
                        .multiply(appliedCoupon.getDiscountValue())
                        .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                if (appliedCoupon.getMaxDiscount() != null && discountAmount.compareTo(appliedCoupon.getMaxDiscount()) > 0) {
                    discountAmount = appliedCoupon.getMaxDiscount().setScale(2, RoundingMode.HALF_UP);
                }
            } else {
                discountAmount = appliedCoupon.getDiscountValue().setScale(2, RoundingMode.HALF_UP);
            }
            if (discountAmount.compareTo(totalBeforeDiscount) >= 0) {
                discountAmount = totalBeforeDiscount.subtract(BigDecimal.ONE).max(BigDecimal.ZERO);
            }
            appliedCoupon.setTimesUsed(appliedCoupon.getTimesUsed() + 1);
            couponRepository.save(appliedCoupon);
        }

        BigDecimal finalAmount = totalBeforeDiscount.subtract(discountAmount).max(BigDecimal.ONE).setScale(2, RoundingMode.HALF_UP);

        CommissionCalculationService.CommissionBreakdown commissionBreakdown =
                commissionCalculationService.calculateBreakdown(finalAmount, turf.getOwner(), now);
        BigDecimal platformCommission = commissionBreakdown.commissionAmount();
        BigDecimal ownerShare = commissionBreakdown.ownerAmount();

        Booking booking = Booking.builder()
                .user(user)
                .turf(turf)
                .bookingDate(request.getBookingDate())
                .startTime(request.getStartTime())
                .endTime(request.getEndTime())
                .durationHours(breakdown.durationHours())
                .baseAmount(breakdown.baseAmount())
                .peakSurcharge(breakdown.surcharge())
                .coupon(appliedCoupon)
                .discountAmount(discountAmount)
                .finalAmount(finalAmount)
                .platformCommission(platformCommission)
                .ownerShare(ownerShare)
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .advanceAmount(finalAmount)
                .cashAmount(BigDecimal.ZERO)
                .paymentStatus(PaymentStatus.PENDING)
                .bookingStatus(BookingStatus.PENDING)
                .reservedUntil(now.plusMinutes(reservationExpiryMinutes))
                .idempotencyKey(idempotencyKey)
                .build();

        PaymentGatewayProvider activeProvider = paymentProviderService.resolveProvider(request.getPaymentProvider());
        booking.setPaymentProvider(activeProvider.name());

        Booking saved;
        try {
            saved = bookingRepository.saveAndFlush(booking);
        } catch (DataIntegrityViolationException ex) {
            throw new BookingAlreadyExistsException("Slot overlaps an existing booking or reservation");
        }

        commissionCalculationService.getOrCreateSnapshotForBooking(saved);

        BookingDto dto = mapToDto(saved);
        if (activeProvider == PaymentGatewayProvider.CASHFREE) {
            CashfreeOrderResponse cfOrder = cashfreePaymentService.createOrder(
                    CashfreeOrderRequest.builder()
                            .bookingId(saved.getId())
                            .transactionType("BOOKING_PAYMENT")
                            .currency("INR")
                            .build(),
                    userId,
                    idempotencyKey != null ? "bk-" + saved.getId() : null);
            dto.setPaymentProvider(PaymentGatewayProvider.CASHFREE.name());
            dto.setPaymentOrderId(cfOrder.getOrderId());
            dto.setPaymentSessionId(cfOrder.getPaymentSessionId());
            dto.setCashfreeEnvironment(cfOrder.getEnvironment());
            dto.setPlatformCommission(cfOrder.getCommissionAmount());
            dto.setOwnerShare(cfOrder.getOwnerAmount());
        } else {
            PaymentOrderRequest orderReq = PaymentOrderRequest.builder()
                    .amount(finalAmount)
                    .currency("INR")
                    .bookingId(saved.getId())
                    .transactionType("BOOKING_PAYMENT")
                    .build();

            PaymentOrderResponse orderRes = paymentService.createOrder(orderReq, userId);
            dto.setPaymentProvider(PaymentGatewayProvider.RAZORPAY.name());
            dto.setPaymentOrderId(orderRes.getId());
            dto.setRazorpayOrderId(orderRes.getId());
        }
        return dto;
    }

    // ─── Reservation expiration ──────────────────────────────────────────────

    @Transactional
    public int releaseExpiredReservations() {
        LocalDateTime now = timeProvider.nowDateTime();
        List<Booking> candidates = bookingRepository.findExpiredPendingReservations(now);
        int count = 0;
        for (Booking candidate : candidates) {
            Booking locked = bookingRepository.findByIdForUpdate(candidate.getId()).orElse(null);
            if (locked == null || !locked.isReservationExpired(now)) {
                continue;
            }
            if (hasCapturedPayment(locked.getId())) {
                locked.setPaymentStatus(PaymentStatus.PAID);
                locked.setBookingStatus(BookingStatus.CONFIRMED);
                bookingRepository.save(locked);
                continue;
            }
            locked.setBookingStatus(BookingStatus.EXPIRED);
            locked.setExpiredAt(now);
            bookingRepository.save(locked);
            count++;
        }
        return count;
    }

    // ─── Owner actions ────────────────────────────────────────────────────────

    @Transactional
    public BookingDto confirmBooking(UUID bookingId, UUID ownerUserId) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));

        if (!booking.getTurf().getOwner().getUser().getId().equals(ownerUserId)) {
            throw new InvalidRequestException("You do not own this turf");
        }
        if (booking.getBookingStatus() == BookingStatus.CONFIRMED) {
            throw new InvalidRequestException("Booking is already confirmed");
        }
        if (booking.getBookingStatus() == BookingStatus.CANCELLED || booking.getBookingStatus() == BookingStatus.EXPIRED) {
            throw new InvalidRequestException("Cannot confirm a cancelled or expired booking");
        }

        boolean onlineMethod = booking.getPaymentMethod() == PaymentMethod.FULL_ONLINE
                || booking.getPaymentMethod() == PaymentMethod.ONLINE;
        if (onlineMethod && booking.getPaymentStatus() != PaymentStatus.PAID
                && booking.getPaymentStatus() != PaymentStatus.COMPLETED) {
            throw new InvalidRequestException(
                    "Online booking cannot be manually confirmed before verified gateway payment");
        }

        booking.setBookingStatus(BookingStatus.CONFIRMED);
        Booking saved = bookingRepository.save(booking);
        sendConfirmationEmailQuietly(saved);
        return mapToDto(saved);
    }

    @Transactional
    public BookingDto completeBooking(UUID bookingId, UUID ownerUserId) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));

        if (!booking.getTurf().getOwner().getUser().getId().equals(ownerUserId)) {
            throw new InvalidRequestException("You do not own this turf");
        }
        if (booking.getBookingStatus() == BookingStatus.CANCELLED || booking.getBookingStatus() == BookingStatus.EXPIRED) {
            throw new InvalidRequestException("Cannot complete a cancelled or expired booking");
        }
        if (booking.getBookingStatus() == BookingStatus.COMPLETED) {
            throw new InvalidRequestException("Booking is already completed");
        }

        boolean onlineMethod = booking.getPaymentMethod() == PaymentMethod.FULL_ONLINE
                || booking.getPaymentMethod() == PaymentMethod.ONLINE;
        if (onlineMethod && booking.getPaymentStatus() != PaymentStatus.PAID
                && booking.getPaymentStatus() != PaymentStatus.COMPLETED) {
            throw new InvalidRequestException("Cannot complete an unpaid online booking");
        }
        if (!onlineMethod && booking.getPaymentStatus() == PaymentStatus.PENDING) {
            booking.setPaymentStatus(PaymentStatus.PAID);
        }

        booking.setBookingStatus(BookingStatus.COMPLETED);

        User user = booking.getUser();
        int pointsToAward = booking.getFinalAmount()
                .divide(BigDecimal.valueOf(10), 0, RoundingMode.DOWN).intValue();
        if (pointsToAward > 0) {
            user.setLoyaltyPoints((user.getLoyaltyPoints() != null ? user.getLoyaltyPoints() : 0) + pointsToAward);
            userRepository.save(user);
        }

        Booking saved = bookingRepository.save(booking);
        return mapToDto(saved);
    }

    @Transactional
    public BookingDto collectPayment(UUID bookingId, UUID ownerUserId) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));

        if (!booking.getTurf().getOwner().getUser().getId().equals(ownerUserId)) {
            throw new InvalidRequestException("You do not own this turf");
        }
        if (booking.getPaymentMethod() == PaymentMethod.FULL_ONLINE
                || booking.getPaymentMethod() == PaymentMethod.ONLINE) {
            throw new InvalidRequestException(
                    "Manual cash collection is disabled for 100% online bookings");
        }
        if (booking.getPaymentStatus() == PaymentStatus.PAID || booking.getPaymentStatus() == PaymentStatus.COMPLETED) {
            throw new InvalidRequestException("Payment is already fully collected");
        }

        booking.setPaymentStatus(PaymentStatus.PAID);
        Booking saved = bookingRepository.save(booking);
        return mapToDto(saved);
    }

    // ─── Cancel ──────────────────────────────────────────────────────────────

    @Transactional
    public BookingDto cancelBooking(UUID bookingId, UUID userId, BookingCancellationRequest request) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));

        validateCancellationPermission(booking, userId);
        boolean isOwnerInitiated = booking.getTurf().getOwner() != null
                && booking.getTurf().getOwner().getUser().getId().equals(userId)
                && !booking.getUser().getId().equals(userId);
        int minHours = resolveMinimumCancellationHours();
        validateCancellationEligibility(booking, isOwnerInitiated, minHours);

        BigDecimal refundAmount = isOwnerInitiated
                ? refundService.calculateOwnerCancellationRefundAmount(booking)
                : refundService.calculateCancellationRefundAmount(booking);

        booking.setBookingStatus(BookingStatus.CANCELLED);
        booking.setCancellationReason(request.getReason());
        booking.setCancellationTime(timeProvider.nowDateTime());
        booking.setRefundAmount(refundAmount);
        booking.setRefundMethod(request.getRefundMethod());

        if (Boolean.TRUE.equals(request.getRequestRefund()) && refundAmount.compareTo(BigDecimal.ZERO) > 0) {
            var refundDto = refundService.initiateCancellationRefund(
                    booking, refundAmount, request.getRefundMethod(), request.getReason(), userId.toString());
            if (refundDto != null) {
                booking.setRefundMethod(refundDto.getRefundMethod());
            }
        }

        Booking saved = bookingRepository.save(booking);
        try {
            emailService.sendBookingCancellation(
                    saved.getUser().getEmail(),
                    saved.getUser().getFullName(),
                    saved.getTurf().getName(),
                    saved.getBookingDate().toString(),
                    request.getReason() != null && !request.getReason().isBlank()
                            ? request.getReason() : "Cancelled by owner/user");
        } catch (Exception ignored) {
        }
        return mapToDto(saved);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> getCancellationPolicy(UUID bookingId) {
        Booking booking = bookingRepository.findById(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));

        int minHours = resolveMinimumCancellationHours();
        Map<String, Object> policy = new HashMap<>();
        policy.put("bookingId", bookingId);
        policy.put("bookingDate", booking.getBookingDate());
        policy.put("bookingTime", booking.getStartTime());
        policy.put("totalAmount", booking.getFinalAmount());
        policy.put("minimumCancellationHours", minHours);
        policy.put("cancellationDeadline",
                LocalDateTime.of(booking.getBookingDate(), booking.getStartTime()).minusHours(minHours));
        policy.put("refundPolicy", getRefundPolicy(minHours));
        policy.put("isCancellable", isCancellable(booking, minHours));
        policy.put("estimatedRefund", refundService.calculateCancellationRefundAmount(booking));
        return policy;
    }

    @Transactional
    public void requestCancellation(UUID bookingId, UUID userId, BookingCancellationRequest request) {
        Booking booking = bookingRepository.findByIdForUpdate(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", bookingId));
        validateCancellationPermission(booking, userId);
        booking.setBookingStatus(BookingStatus.CANCELLATION_REQUESTED);
        booking.setCancellationReason(request.getReason());
        booking.setCancellationTime(timeProvider.nowDateTime());
        bookingRepository.save(booking);
    }

    // ─── Reschedule ───────────────────────────────────────────────────────────

    @Transactional
    public BookingDto rescheduleBooking(UUID userId, BookingRescheduleRequest request) {
        Booking booking = bookingRepository.findByIdForUpdate(request.getBookingId())
                .orElseThrow(() -> new ResourceNotFoundException("Booking", "id", request.getBookingId()));

        validateReschedulePermission(booking, userId);
        validateRescheduleEligibility(booking);

        TurfListing turf = turfListingRepository.findByIdForUpdate(booking.getTurf().getId())
                .orElseThrow(() -> new InvalidRequestException("Turf not found"));
        validateScheduleWindow(turf, request.getNewDate(), request.getNewStartTime(), request.getNewEndTime());

        List<AvailabilitySlot> explicitSlots = availabilitySlotRepository.findByTurfIdAndDate(
                turf.getId(), request.getNewDate());
        for (AvailabilitySlot slot : explicitSlots) {
            if ((slot.getStatus() == SlotStatus.BLOCKED || slot.getStatus() == SlotStatus.MAINTENANCE)
                    && isOverlapping(request.getNewStartTime(), request.getNewEndTime(),
                            slot.getStartTime(), slot.getEndTime())) {
                throw new InvalidRequestException("Requested time slot is blocked for maintenance");
            }
        }

        LocalDateTime now = timeProvider.nowDateTime();
        List<Booking> existing = bookingRepository.findByTurfIdAndDateForUpdate(turf.getId(), request.getNewDate());
        for (Booking e : existing) {
            if (e.getId().equals(booking.getId())) {
                continue;
            }
            if (e.isReservationExpired(now) && !hasCapturedPayment(e.getId())) {
                e.setBookingStatus(BookingStatus.EXPIRED);
                e.setExpiredAt(now);
                bookingRepository.save(e);
                continue;
            }
            if (isOverlapping(request.getNewStartTime(), request.getNewEndTime(), e.getStartTime(), e.getEndTime())) {
                throw new InvalidRequestException("Requested time slot is already booked");
            }
        }

        PriceBreakdown newBreakdown = calculatePriceBreakdown(
                turf, request.getNewDate(), request.getNewStartTime(), request.getNewEndTime());
        BigDecimal priceDifference = newBreakdown.finalAmount().subtract(booking.getFinalAmount());

        LocalDateTime oldDateTime = LocalDateTime.of(booking.getBookingDate(), booking.getStartTime());
        booking.setBookingDate(request.getNewDate());
        booking.setStartTime(request.getNewStartTime());
        booking.setEndTime(request.getNewEndTime());
        booking.setDurationHours(newBreakdown.durationHours());
        booking.setBaseAmount(newBreakdown.baseAmount());
        booking.setPeakSurcharge(newBreakdown.surcharge());
        booking.setRescheduledAt(now);
        booking.setRescheduleReason(request.getReason());
        booking.setRescheduleNotes(request.getNotes());
        booking.setOldDateTime(oldDateTime);

        if (priceDifference.compareTo(BigDecimal.ZERO) > 0) {
            if (booking.getPaymentStatus() == PaymentStatus.PAID) {
                throw new InvalidRequestException(
                        "New slot costs ₹" + priceDifference + " more; please cancel and book the higher-priced slot");
            }
            booking.setAdditionalAmount(priceDifference);
            booking.setFinalAmount(newBreakdown.finalAmount());
            commissionCalculationService.recalculateUnpaidBookingCommission(booking);
        } else if (priceDifference.compareTo(BigDecimal.ZERO) < 0 && booking.getPaymentStatus() == PaymentStatus.PAID) {
            BigDecimal diffRefund = priceDifference.abs().setScale(2, RoundingMode.HALF_UP);
            booking.setFinalAmount(newBreakdown.finalAmount());
            booking.setRefundAmount(diffRefund);
            refundService.initiateCancellationRefund(
                    booking, diffRefund, "WALLET", "Reschedule price difference", userId.toString());
        } else {
            booking.setFinalAmount(newBreakdown.finalAmount());
            if (booking.getPaymentStatus() != PaymentStatus.PAID) {
                commissionCalculationService.recalculateUnpaidBookingCommission(booking);
            }
        }

        try {
            return mapToDto(bookingRepository.saveAndFlush(booking));
        } catch (DataIntegrityViolationException ex) {
            throw new InvalidRequestException("Requested time slot is already booked");
        }
    }

    // ─── Owner analytics/stats ────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public Map<String, Object> getOwnerStats(UUID userId) {
        TurfOwner owner = turfOwnerRepository.findByUserId(userId).orElse(null);
        if (owner == null) {
            return Map.of("todayRevenue", BigDecimal.ZERO,
                    "weeklyRevenue", BigDecimal.ZERO, "occupancyRate", 0, "pendingSettlements", 0);
        }

        List<Booking> ownerBookings = bookingRepository.findAllByTurfOwnerId(owner.getId());
        BigDecimal todayRevenue = BigDecimal.ZERO;
        BigDecimal weeklyRevenue = BigDecimal.ZERO;
        int pendingSettlements = 0;
        LocalDate today = timeProvider.today();
        LocalDate weekAgo = today.minusDays(7);

        for (Booking b : ownerBookings) {
            if (b.getBookingStatus() == BookingStatus.CONFIRMED || b.getBookingStatus() == BookingStatus.COMPLETED) {
                if (b.getBookingDate().isEqual(today)) {
                    todayRevenue = todayRevenue.add(nvl(b.getFinalAmount()));
                }
                if (!b.getBookingDate().isBefore(weekAgo) && !b.getBookingDate().isAfter(today)) {
                    weeklyRevenue = weeklyRevenue.add(nvl(b.getFinalAmount()));
                }
            }
            if ((b.getBookingStatus() == BookingStatus.COMPLETED)
                    && (b.getPaymentStatus() == PaymentStatus.PAID || b.getPaymentStatus() == PaymentStatus.COMPLETED)
                    && b.getSettlementId() == null) {
                pendingSettlements++;
            }
        }

        long turfsCount = turfListingRepository.findByOwnerId(owner.getId()).size();
        long availableSlotsLastWeek = Math.max(1, turfsCount * 14 * 7);
        long recentBookings = ownerBookings.stream()
                .filter(b -> b.getBookingStatus() == BookingStatus.CONFIRMED || b.getBookingStatus() == BookingStatus.COMPLETED)
                .filter(b -> !b.getBookingDate().isBefore(weekAgo) && !b.getBookingDate().isAfter(today))
                .count();
        int occupancyRate = (int) Math.min(100, (recentBookings * 100) / availableSlotsLastWeek);

        return Map.of("todayRevenue", todayRevenue, "weeklyRevenue", weeklyRevenue,
                "occupancyRate", occupancyRate, "pendingSettlements", pendingSettlements);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> getOwnerAnalytics(UUID userId) {
        TurfOwner owner = turfOwnerRepository.findByUserId(userId).orElse(null);
        if (owner == null) {
            return Map.of("heatmap", List.of(), "topSlots", List.of(),
                    "popularSports", List.of(), "totalBookings", 0, "totalRevenue", BigDecimal.ZERO);
        }

        List<Booking> ownerBookings = bookingRepository.findAllByTurfOwnerId(owner.getId()).stream()
                .filter(b -> b.getBookingStatus() != BookingStatus.CANCELLED && b.getBookingStatus() != BookingStatus.EXPIRED)
                .toList();
        LocalDate today = timeProvider.today();

        Map<String, Object> heatmapByDay = new java.util.LinkedHashMap<>();
        String[] dayLabels = {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"};
        for (int i = 6; i >= 0; i--) {
            LocalDate d = today.minusDays(i);
            String label = dayLabels[d.getDayOfWeek().getValue() - 1];
            long count = ownerBookings.stream().filter(b -> b.getBookingDate() != null && b.getBookingDate().isEqual(d)).count();
            BigDecimal rev = ownerBookings.stream()
                    .filter(b -> b.getBookingDate() != null && b.getBookingDate().isEqual(d) && b.getFinalAmount() != null)
                    .map(Booking::getFinalAmount)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
            heatmapByDay.put(label, Map.of("label", label, "bookings", count, "revenue", rev));
        }

        Map<Integer, Long> slotCounts = new TreeMap<>();
        ownerBookings.forEach(b -> {
            if (b.getStartTime() != null) {
                slotCounts.merge(b.getStartTime().getHour(), 1L, Long::sum);
            }
        });
        List<Map<String, Object>> topSlots = slotCounts.entrySet().stream()
                .sorted(Map.Entry.<Integer, Long>comparingByValue().reversed())
                .limit(5)
                .map(e -> Map.<String, Object>of(
                        "slot", String.format("%02d:00 - %02d:00", e.getKey(), (e.getKey() + 1) % 24),
                        "bookings", e.getValue()))
                .toList();

        Map<String, Long> sportCount = new java.util.LinkedHashMap<>();
        ownerBookings.forEach(b -> {
            if (b.getTurf() != null && b.getTurf().getSportType() != null) {
                sportCount.merge(b.getTurf().getSportType().name(), 1L, Long::sum);
            }
        });
        List<Map<String, Object>> popularSports = sportCount.entrySet().stream()
                .sorted(Map.Entry.<String, Long>comparingByValue().reversed())
                .map(e -> Map.<String, Object>of("sport", e.getKey(), "bookings", e.getValue()))
                .toList();

        BigDecimal totalRevenue = ownerBookings.stream()
                .filter(b -> b.getFinalAmount() != null)
                .map(Booking::getFinalAmount)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        Map<String, Object> result = new java.util.LinkedHashMap<>();
        result.put("heatmap", new java.util.ArrayList<>(heatmapByDay.values()));
        result.put("topSlots", topSlots);
        result.put("popularSports", popularSports);
        result.put("totalBookings", ownerBookings.size());
        result.put("totalRevenue", totalRevenue);
        return result;
    }

    // ─── Private helpers ──────────────────────────────────────────────────────

    private void validateScheduleWindow(TurfListing turf, LocalDate date, LocalTime start, LocalTime end) {
        LocalDate today = timeProvider.today();
        LocalTime nowTime = timeProvider.nowTime();
        if (date.isBefore(today)) {
            throw new InvalidRequestException("Cannot book for a past date");
        }
        if (date.isEqual(today) && start.isBefore(nowTime)) {
            throw new InvalidRequestException("Cannot book a time slot that has already passed");
        }

        PlatformSettings settings = settingsRepository.getSettings();
        int maxDays = (settings != null && settings.getMaximumAdvanceBookingDays() != null)
                ? settings.getMaximumAdvanceBookingDays() : 30;
        if (date.isAfter(today.plusDays(maxDays))) {
            throw new InvalidRequestException("Cannot book more than " + maxDays + " days in advance");
        }

        LocalTime opening = turf.getOpeningTime();
        LocalTime closing = turf.getClosingTime();
        if (opening != null && closing != null) {
            boolean isWithinHours = opening.isBefore(closing)
                    && !start.isBefore(opening)
                    && !end.isAfter(closing);
            if (!isWithinHours) {
                throw new InvalidRequestException(
                        "Booking time must be within turf operating hours: " + opening + " to " + closing);
            }
        }
    }

    private PriceBreakdown calculatePriceBreakdown(TurfListing turf, LocalDate date, LocalTime start, LocalTime end) {
        List<DynamicPricingRule> rules = dynamicPricingRuleRepository.findByTurfIdAndIsActiveTrue(turf.getId());
        long totalMinutes = ChronoUnit.MINUTES.between(start, end);
        BigDecimal durationHours = BigDecimal.valueOf(totalMinutes)
                .divide(BigDecimal.valueOf(60), 2, RoundingMode.HALF_UP);
        BigDecimal baseAmount = turf.getHourlyRate().multiply(durationHours).setScale(2, RoundingMode.HALF_UP);

        BigDecimal totalFinal = BigDecimal.ZERO;
        LocalTime cursor = start;
        while (cursor.isBefore(end)) {
            LocalTime next = cursor.plusHours(1);
            if (next.isAfter(end)) {
                next = end;
            }
            totalFinal = totalFinal.add(SlotService.computeHourlySlotPrice(turf, date, cursor, next, rules));
            cursor = next;
        }
        totalFinal = totalFinal.setScale(2, RoundingMode.HALF_UP);
        BigDecimal surcharge = totalFinal.subtract(baseAmount).max(BigDecimal.ZERO).setScale(2, RoundingMode.HALF_UP);
        return new PriceBreakdown(durationHours, baseAmount, surcharge, totalFinal);
    }

    private boolean hasCapturedPayment(UUID bookingId) {
        return transactionRepository.findFirstByBookingIdAndStatusAndTransactionTypeOrderByCreatedAtDesc(
                bookingId, TransactionStatus.SUCCESS, TransactionType.BOOKING_PAYMENT).isPresent();
    }

    private void attachExistingOrderId(Booking booking, BookingDto dto) {
        if (booking.getBookingStatus() == BookingStatus.PENDING) {
            Optional<PaymentOrder> cfOrder = paymentOrderRepository
                    .findFirstByBookingIdAndProviderAndPaymentStatusInOrderByCreatedAtDesc(
                            booking.getId(),
                            PaymentGatewayProvider.CASHFREE,
                            List.of(PaymentOrderStatus.CREATED, PaymentOrderStatus.PENDING));
            if (cfOrder.isPresent()) {
                dto.setPaymentProvider(PaymentGatewayProvider.CASHFREE.name());
                dto.setPaymentOrderId(cfOrder.get().getProviderOrderId());
                dto.setPaymentSessionId(cfOrder.get().getPaymentSessionId());
                return;
            }
            transactionRepository.findFirstByBookingIdAndTransactionTypeOrderByCreatedAtDesc(
                    booking.getId(), TransactionType.BOOKING_PAYMENT)
                    .ifPresent(tx -> {
                        dto.setPaymentOrderId(tx.getGatewayOrderId());
                        dto.setRazorpayOrderId(tx.getGatewayOrderId());
                    });
        }
    }

    private void sendConfirmationEmailQuietly(Booking saved) {
        try {
            emailService.sendBookingConfirmation(
                    saved.getUser().getEmail(),
                    saved.getUser().getFullName(),
                    saved.getTurf().getName(),
                    saved.getBookingDate().toString(),
                    saved.getStartTime().toString(),
                    saved.getEndTime().toString(),
                    saved.getId().toString(),
                    saved.getFinalAmount() != null ? saved.getFinalAmount().doubleValue() : 0);
        } catch (Exception ignored) {
        }
    }

    private boolean isOwnerSubscriptionValid(TurfOwner owner) {
        if (owner == null || !owner.isActive()) {
            return false;
        }
        LocalDateTime now = timeProvider.nowDateTime();
        String status = owner.getSubscriptionStatus();
        if (status == null || "TRIAL".equalsIgnoreCase(status)) {
            return owner.getTrialEndsAt() != null && now.isBefore(owner.getTrialEndsAt());
        }
        if ("ACTIVE".equalsIgnoreCase(status)) {
            return owner.getSubscriptionExpiresAt() != null && now.isBefore(owner.getSubscriptionExpiresAt());
        }
        return false;
    }

    private void validateCancellationPermission(Booking booking, UUID userId) {
        if (booking.getUser().getId().equals(userId)) {
            return;
        }
        if (booking.getTurf().getOwner() != null && booking.getTurf().getOwner().getUser().getId().equals(userId)) {
            return;
        }
        throw new InvalidRequestException("You don't have permission to cancel this booking");
    }

    private int resolveMinimumCancellationHours() {
        PlatformSettings settings = settingsRepository.getSettings();
        return (settings != null && settings.getMinimumCancellationHours() != null
                && settings.getMinimumCancellationHours() >= 0)
                ? settings.getMinimumCancellationHours()
                : 2;
    }

    private void validateCancellationEligibility(Booking booking, boolean isOwnerInitiated, int minHours) {
        if (booking.getBookingStatus() == BookingStatus.CANCELLED) {
            throw new InvalidRequestException("Booking is already cancelled");
        }
        if (booking.getBookingStatus() == BookingStatus.EXPIRED) {
            throw new InvalidRequestException("Booking reservation has already expired");
        }
        if (booking.getBookingStatus() == BookingStatus.COMPLETED) {
            throw new InvalidRequestException("Cannot cancel a completed booking");
        }

        if (!isOwnerInitiated) {
            LocalDateTime bookingDT = LocalDateTime.of(booking.getBookingDate(), booking.getStartTime());
            if (Duration.between(timeProvider.nowDateTime(), bookingDT).toHours() < minHours) {
                throw new InvalidRequestException(
                        "Cannot cancel less than " + minHours + " hours before start time");
            }
        }
    }

    private Map<String, Object> getRefundPolicy(int minHours) {
        Map<String, Object> policy = new HashMap<>();
        policy.put("fullRefundHours", 48);
        policy.put("partialRefundHours", 24);
        policy.put("minimumRefundHours", minHours);
        policy.put("fullRefundPercentage", 100);
        policy.put("partialRefundPercentage", 50);
        policy.put("minimumRefundPercentage", 25);
        return policy;
    }

    private boolean isCancellable(Booking booking, int minHours) {
        if (booking.getBookingStatus() == BookingStatus.CANCELLED
                || booking.getBookingStatus() == BookingStatus.EXPIRED
                || booking.getBookingStatus() == BookingStatus.COMPLETED) {
            return false;
        }
        LocalDateTime bookingDT = LocalDateTime.of(booking.getBookingDate(), booking.getStartTime());
        return Duration.between(timeProvider.nowDateTime(), bookingDT).toHours() >= minHours;
    }

    private void validateReschedulePermission(Booking booking, UUID userId) {
        if (booking.getUser().getId().equals(userId)) {
            return;
        }
        if (booking.getTurf().getOwner() != null && booking.getTurf().getOwner().getUser().getId().equals(userId)) {
            return;
        }
        throw new InvalidRequestException("You don't have permission to reschedule this booking");
    }

    private void validateRescheduleEligibility(Booking booking) {
        if (booking.getBookingStatus() == BookingStatus.CANCELLED
                || booking.getBookingStatus() == BookingStatus.EXPIRED) {
            throw new InvalidRequestException("Cannot reschedule a cancelled or expired booking");
        }
        if (booking.getBookingStatus() == BookingStatus.COMPLETED) {
            throw new InvalidRequestException("Cannot reschedule a completed booking");
        }
        LocalDateTime bookingDT = LocalDateTime.of(booking.getBookingDate(), booking.getStartTime());
        if (Duration.between(timeProvider.nowDateTime(), bookingDT).toHours() < 4) {
            throw new InvalidRequestException("Cannot reschedule less than 4 hours before start time");
        }
    }

    private boolean isOverlapping(LocalTime s1, LocalTime e1, LocalTime s2, LocalTime e2) {
        return s1.isBefore(e2) && s2.isBefore(e1);
    }

    private BigDecimal nvl(BigDecimal v) {
        return v != null ? v : BigDecimal.ZERO;
    }

    private BookingDto mapToDto(Booking booking) {
        TurfListingDto turfDto = turfService.mapToDto(booking.getTurf());

        UserDto userDto = null;
        if (booking.getUser() != null) {
            userDto = UserDto.builder()
                    .userId(booking.getUser().getId().toString())
                    .email(booking.getUser().getEmail())
                    .phone(booking.getUser().getPhone())
                    .fullName(booking.getUser().getFullName())
                    .role(booking.getUser().getRole())
                    .build();
        }

        return BookingDto.builder()
                .bookingId(booking.getId().toString())
                .userId(booking.getUser().getId())
                .turfId(booking.getTurf().getId())
                .turfName(booking.getTurf().getName())
                .bookingDate(booking.getBookingDate())
                .startTime(booking.getStartTime())
                .endTime(booking.getEndTime())
                .durationHours(booking.getDurationHours())
                .baseAmount(booking.getBaseAmount())
                .discountAmount(booking.getDiscountAmount())
                .finalAmount(booking.getFinalAmount())
                .platformCommission(booking.getPlatformCommission())
                .ownerShare(booking.getOwnerShare())
                .advanceAmount(booking.getAdvanceAmount())
                .cashAmount(booking.getCashAmount())
                .refundAmount(booking.getRefundAmount())
                .paymentMethod(booking.getPaymentMethod())
                .paymentStatus(booking.getPaymentStatus())
                .bookingStatus(booking.getBookingStatus())
                .paymentProvider(booking.getPaymentProvider())
                .reservedUntil(booking.getReservedUntil())
                .expiredAt(booking.getExpiredAt())
                .cancellationReason(booking.getCancellationReason())
                .cancellationTime(booking.getCancellationTime())
                .refundMethod(booking.getRefundMethod())
                .rescheduledAt(booking.getRescheduledAt())
                .rescheduleReason(booking.getRescheduleReason())
                .oldDateTime(booking.getOldDateTime())
                .createdAt(booking.getCreatedAt())
                .updatedAt(booking.getUpdatedAt())
                .user(userDto)
                .turf(turfDto)
                .build();
    }

    private Pageable paged(int page, int limit) {
        return PageRequest.of(Math.max(0, page - 1), Math.max(1, limit),
                Sort.by(Sort.Direction.DESC, "bookingDate", "startTime"));
    }

    private record PriceBreakdown(
            BigDecimal durationHours,
            BigDecimal baseAmount,
            BigDecimal surcharge,
            BigDecimal finalAmount) {
    }
}
