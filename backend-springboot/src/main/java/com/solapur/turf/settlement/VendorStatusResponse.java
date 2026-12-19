package com.solapur.turf.settlement;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class VendorStatusResponse {
    private UUID id;
    private UUID ownerId;
    private String businessName;
    private String provider;
    private String providerVendorId;
    private VendorOnboardingStatus onboardingStatus;
    private VendorKycStatus kycStatus;
    private VendorSettlementEligibility settlementEligibility;
    private boolean eligibleForAutoSplit;
    private boolean bankVerified;
    private String settlementStatus;
    private Integer scheduleOption;
    private String rejectionReason;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
