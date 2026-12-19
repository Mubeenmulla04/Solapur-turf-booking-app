package com.solapur.turf.payment;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CashfreeVerificationRequest {

    @NotBlank(message = "Cashfree orderId is required")
    private String orderId;

    private String cfPaymentId;

    private String paymentMethod;
}
