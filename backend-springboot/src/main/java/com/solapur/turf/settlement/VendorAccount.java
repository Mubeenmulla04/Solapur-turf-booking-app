package com.solapur.turf.settlement;

import com.solapur.turf.common.BaseEntity;
import com.solapur.turf.turf.TurfOwner;
import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Entity
@Table(name = "vendor_accounts")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class VendorAccount extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(columnDefinition = "uuid")
    private UUID id;

    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "turf_owner_id", nullable = false, unique = true)
    private TurfOwner turfOwner;

    @Column(name = "provider", nullable = false, length = 32)
    @Builder.Default
    private String provider = "CASHFREE";

    @Column(name = "provider_vendor_id", nullable = false, unique = true, length = 128)
    private String providerVendorId;

    @Enumerated(EnumType.STRING)
    @Column(name = "onboarding_status", nullable = false, length = 32)
    @Builder.Default
    private VendorOnboardingStatus onboardingStatus = VendorOnboardingStatus.NOT_STARTED;

    @Enumerated(EnumType.STRING)
    @Column(name = "kyc_status", nullable = false, length = 32)
    @Builder.Default
    private VendorKycStatus kycStatus = VendorKycStatus.NOT_SUBMITTED;

    @Enumerated(EnumType.STRING)
    @Column(name = "settlement_eligibility", nullable = false, length = 32)
    @Builder.Default
    private VendorSettlementEligibility settlementEligibility = VendorSettlementEligibility.NOT_ELIGIBLE;

    @Column(name = "bank_verified", nullable = false)
    @Builder.Default
    private boolean bankVerified = false;

    @Column(name = "settlement_status", nullable = false, length = 32)
    @Builder.Default
    private String settlementStatus = "PENDING";

    @Column(name = "schedule_option", nullable = false)
    @Builder.Default
    private Integer scheduleOption = 1;

    @Column(name = "rejection_reason", columnDefinition = "TEXT")
    private String rejectionReason;

    public boolean isEligibleForAutoSplit() {
        return onboardingStatus == VendorOnboardingStatus.ACTIVE
                && kycStatus == VendorKycStatus.VERIFIED
                && settlementEligibility == VendorSettlementEligibility.ELIGIBLE;
    }
}
