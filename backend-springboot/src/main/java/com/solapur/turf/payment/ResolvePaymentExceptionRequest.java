package com.solapur.turf.payment;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.Data;

@Data
public class ResolvePaymentExceptionRequest {
    @NotBlank(message = "Status is required")
    @Pattern(regexp = "^(RESOLVED|REFUNDED)$", message = "Status must be RESOLVED or REFUNDED")
    private String status;

    @NotBlank(message = "Resolution notes are required")
    private String resolutionNotes;
}
