package com.solapur.turf.settlement;

import jakarta.validation.constraints.Pattern;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class VendorOnboardingRequest {

    private String accountHolderName;

    private String bankAccountNumber;

    @Pattern(regexp = "^$|^[A-Za-z]{4}0[A-Za-z0-9]{6}$", message = "Invalid IFSC format")
    private String ifscCode;

    /**
     * UPI VPA is used ONLY when bank account + IFSC are not provided (Cashfree accepts bank OR upi, not both).
     */
    private String upiVpa;

    @Pattern(regexp = "^$|^[A-Z]{5}[0-9]{4}[A-Z]$", message = "Invalid PAN format")
    private String panNumber;

    private String gstNumber;

    @Builder.Default
    private String accountType = "INDIVIDUAL";

    @Builder.Default
    private Integer scheduleOption = 1;
}
