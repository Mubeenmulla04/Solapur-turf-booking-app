package com.solapur.turf.payment;

import com.solapur.turf.booking.BookingStatus;
import lombok.Builder;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.UUID;

@Data
@Builder
public class PaymentReceiptDto {
    private UUID bookingId;
    private UUID transactionId;
    private String turfName;
    private LocalDate bookingDate;
    private LocalTime startTime;
    private LocalTime endTime;
    private BigDecimal amountPaid;
    private String currency;
    private PaymentMethod paymentMethod;
    private PaymentStatus paymentStatus;
    private BookingStatus bookingStatus;
    private String gatewayOrderId;
    private String gatewayPaymentId;
    private LocalDateTime paidAt;
    private String receiptNumber;
}
