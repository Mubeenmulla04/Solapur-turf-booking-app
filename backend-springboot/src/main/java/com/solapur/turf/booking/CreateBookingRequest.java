package com.solapur.turf.booking;

import com.solapur.turf.payment.PaymentMethod;
import jakarta.validation.constraints.FutureOrPresent;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;

@Data
@Builder
@AllArgsConstructor
@NoArgsConstructor
public class CreateBookingRequest {

    @NotNull(message = "Turf ID is required")
    private UUID turfId;

    @NotNull(message = "Booking date is required")
    @FutureOrPresent(message = "Booking date must be today or in the future")
    private LocalDate bookingDate;

    @NotNull(message = "Start time is required")
    private LocalTime startTime;

    @NotNull(message = "End time is required")
    private LocalTime endTime;

    @Builder.Default
    private PaymentMethod paymentMethod = PaymentMethod.FULL_ONLINE;

    @Size(max = 50, message = "Coupon code must be 50 characters or fewer")
    private String couponCode;

    private String idempotencyKey;

    @Size(max = 32, message = "Payment provider must be 32 characters or fewer")
    private String paymentProvider;
}
