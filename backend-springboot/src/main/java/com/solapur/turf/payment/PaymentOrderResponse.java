package com.solapur.turf.payment;
import lombok.Builder;
import lombok.Data;

import java.math.BigDecimal;

@Data
@Builder
public class PaymentOrderResponse {
    private String id; // Gateway Order ID
    private String paymentSessionId; // Cashfree payment_session_id when provider is CASHFREE
    private String provider; // CASHFREE or RAZORPAY
    private String environment; // SANDBOX or PRODUCTION
    private String currency;
    private int amount; // Internal amount in integer (paise)
    private BigDecimal amountInr;
    private String status;
}
