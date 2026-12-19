package com.solapur.turf.payment;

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
public class CashfreeOrderResponse {
    private UUID id;
    private UUID bookingId;
    private String provider;
    private String environment;
    private String orderId;
    private String paymentSessionId;
    private BigDecimal amount;
    private String currency;
    private PaymentOrderStatus paymentStatus;
    private BigDecimal commissionPercentage;
    private BigDecimal commissionAmount;
    private BigDecimal ownerAmount;
    private String splitStatus;
    private LocalDateTime createdAt;
}
