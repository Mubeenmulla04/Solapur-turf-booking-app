package com.solapur.turf.booking;

import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.turf.TurfListingDto;
import com.solapur.turf.user.UserDto;
import lombok.Builder;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.UUID;

@Data
@Builder
public class BookingDto {
    private String        bookingId;
    private UUID          userId;
    private UUID          turfId;
    private String        turfName;

    private LocalDate     bookingDate;
    private LocalTime     startTime;
    private LocalTime     endTime;
    private BigDecimal    durationHours;

    private BigDecimal    baseAmount;
    private BigDecimal    discountAmount;
    private BigDecimal    finalAmount;
    private BigDecimal    platformCommission;
    private BigDecimal    ownerShare;
    private BigDecimal    advanceAmount;
    private BigDecimal    cashAmount;
    private BigDecimal    refundAmount;

    private PaymentMethod paymentMethod;
    private PaymentStatus paymentStatus;
    private BookingStatus bookingStatus;
    private String        paymentProvider;
    private String        paymentOrderId;
    private String        paymentSessionId;
    private String        cashfreeEnvironment;

    private LocalDateTime reservedUntil;
    private LocalDateTime expiredAt;

    private String        cancellationReason;
    private LocalDateTime cancellationTime;
    private String        refundMethod;
    private String        razorpayOrderId;
    private String        razorpayPaymentId;
    @Builder.Default
    private String        currency = "INR";

    private LocalDateTime rescheduledAt;
    private String        rescheduleReason;
    private LocalDateTime oldDateTime;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    private UserDto user;
    private TurfListingDto turf;
}
