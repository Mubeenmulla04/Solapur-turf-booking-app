package com.solapur.turf.payment;

import com.solapur.turf.booking.BookingStatus;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PaymentVerificationResponse {
    private UUID bookingId;
    private String orderId;
    private String cfPaymentId;
    private String provider;
    private PaymentOrderStatus paymentStatus;
    private BookingStatus bookingStatus;
    private BigDecimal amount;
    private String currency;
    private String paymentMethod;
    private String bankReference;
    private SplitStatus splitStatus;
    private String splitReference;
    private BigDecimal commissionAmount;
    private BigDecimal ownerAmount;
    private boolean verified;
    private String message;
    private LocalDateTime paymentTime;
}
