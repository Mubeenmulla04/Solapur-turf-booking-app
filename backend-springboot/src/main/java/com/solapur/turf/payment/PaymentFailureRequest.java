package com.solapur.turf.payment;
import lombok.Data;

@Data
public class PaymentFailureRequest {
    private String razorpayOrderId;
    private String razorpayPaymentId;
    private String errorCode;
    private String errorDescription;
}
