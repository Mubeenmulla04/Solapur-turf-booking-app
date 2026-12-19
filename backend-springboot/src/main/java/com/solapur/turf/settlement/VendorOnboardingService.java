package com.solapur.turf.settlement;

import com.solapur.turf.admin.AuditLogService;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.ResourceNotFoundException;
import com.solapur.turf.payment.CashfreeApiClient;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.user.User;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;

@Service
@RequiredArgsConstructor
@Slf4j
public class VendorOnboardingService {

    private final VendorAccountRepository vendorAccountRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final CashfreeApiClient cashfreeApiClient;
    private final AuditLogService auditLogService;

    @Transactional
    public VendorStatusResponse onboardOwnerVendor(User ownerUser, VendorOnboardingRequest request) {
        TurfOwner owner = turfOwnerRepository.findByUserId(ownerUser.getId())
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "userId", ownerUser.getId()));

        if (request != null) {
            if (notBlank(request.getBankAccountNumber())) {
                owner.setBankAccountNumber(request.getBankAccountNumber().trim());
            }
            if (notBlank(request.getIfscCode())) {
                owner.setIfscCode(request.getIfscCode().trim().toUpperCase());
            }
            if (notBlank(request.getUpiVpa())) {
                owner.setUpiId(request.getUpiVpa().trim());
            }
            if (notBlank(request.getPanNumber())) {
                owner.setPanNumber(request.getPanNumber().trim().toUpperCase());
            }
            if (notBlank(request.getGstNumber())) {
                owner.setGstNumber(request.getGstNumber().trim().toUpperCase());
            }
            turfOwnerRepository.save(owner);
        }

        boolean hasBank = notBlank(owner.getBankAccountNumber()) && notBlank(owner.getIfscCode());
        boolean hasUpi = notBlank(owner.getUpiId());
        if (!hasBank && !hasUpi) {
            throw new ApiException(
                    "Provide either a bank account number + IFSC code or a UPI ID for Cashfree Easy Split onboarding",
                    HttpStatus.BAD_REQUEST);
        }

        String vendorId = vendorAccountRepository.findByTurfOwnerId(owner.getId())
                .map(VendorAccount::getProviderVendorId)
                .orElse("vendor_" + owner.getId().toString().replace("-", "").substring(0, 20));

        String accountHolder = (request != null && notBlank(request.getAccountHolderName()))
                ? request.getAccountHolderName().trim()
                : owner.getBusinessName();

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("vendor_id", vendorId);
        payload.put("status", "ACTIVE");
        payload.put("name", owner.getBusinessName());
        payload.put("email", ownerUser.getEmail());
        payload.put("phone", normalizePhone(owner.getContactNumber(), ownerUser.getPhone()));
        payload.put("verify_account", true);
        payload.put("dashboard_access", false);
        payload.put("schedule_option", request != null && request.getScheduleOption() != null ? request.getScheduleOption() : 1);

        // Cashfree accepts EITHER bank OR upi, never both in the same payload
        if (hasBank) {
            payload.put("bank", Map.of(
                    "account_number", owner.getBankAccountNumber().trim(),
                    "account_holder", accountHolder,
                    "ifsc", owner.getIfscCode().trim().toUpperCase()
            ));
        } else {
            payload.put("upi", Map.of(
                    "vpa", owner.getUpiId().trim(),
                    "account_holder", accountHolder
            ));
        }

        Map<String, Object> kyc = new LinkedHashMap<>();
        kyc.put("account_type", request != null && notBlank(request.getAccountType()) ? request.getAccountType().trim().toUpperCase() : "INDIVIDUAL");
        kyc.put("business_type", "Sports and Recreation");
        if (notBlank(owner.getPanNumber())) {
            kyc.put("pan", owner.getPanNumber().trim().toUpperCase());
        }
        if (notBlank(owner.getGstNumber())) {
            kyc.put("gst", owner.getGstNumber().trim().toUpperCase());
        }
        payload.put("kyc_details", kyc);

        CashfreeApiClient.GatewayVendorResult gwResult = cashfreeApiClient.createEasySplitVendor(payload);

        VendorAccount account = vendorAccountRepository.findByTurfOwnerId(owner.getId())
                .orElseGet(() -> VendorAccount.builder()
                        .turfOwner(owner)
                        .provider("CASHFREE")
                        .providerVendorId(vendorId)
                        .build());

        applyGatewayStatus(account, gwResult, hasBank,
                request != null && request.getScheduleOption() != null ? request.getScheduleOption() : 1);
        VendorAccount saved = vendorAccountRepository.save(account);

        try {
            auditLogService.logAction(
                    ownerUser.getId(),
                    ownerUser.getEmail(),
                    "OWNER",
                    "CASHFREE_VENDOR_ONBOARDED",
                    "VendorAccount",
                    saved.getId(),
                    null,
                    "vendorId=" + vendorId + ", status=" + saved.getOnboardingStatus() + ", kyc=" + saved.getKycStatus(),
                    null,
                    null,
                    true,
                    null);
        } catch (Exception ex) {
            log.warn("Audit log failed on vendor onboarding {}: {}", vendorId, ex.getMessage());
        }

        return mapToResponse(saved);
    }

    @Transactional
    public VendorStatusResponse refreshAndGetStatus(User ownerUser) {
        TurfOwner owner = turfOwnerRepository.findByUserId(ownerUser.getId())
                .orElseThrow(() -> new ResourceNotFoundException("TurfOwner", "userId", ownerUser.getId()));

        Optional<VendorAccount> existingOpt = vendorAccountRepository.findByTurfOwnerId(owner.getId());
        if (existingOpt.isEmpty()) {
            return VendorStatusResponse.builder()
                    .ownerId(owner.getId())
                    .businessName(owner.getBusinessName())
                    .provider("CASHFREE")
                    .onboardingStatus(VendorOnboardingStatus.NOT_STARTED)
                    .kycStatus(VendorKycStatus.NOT_SUBMITTED)
                    .settlementEligibility(VendorSettlementEligibility.NOT_ELIGIBLE)
                    .eligibleForAutoSplit(false)
                    .bankVerified(false)
                    .settlementStatus("PENDING")
                    .scheduleOption(1)
                    .build();
        }

        VendorAccount account = existingOpt.get();
        try {
            CashfreeApiClient.GatewayVendorResult gwResult =
                    cashfreeApiClient.fetchEasySplitVendor(account.getProviderVendorId());
            if (!"NOT_FOUND".equalsIgnoreCase(gwResult.status())) {
                applyGatewayStatus(account, gwResult, account.isBankVerified(), account.getScheduleOption());
                account = vendorAccountRepository.save(account);
            }
        } catch (Exception ex) {
            log.debug("Could not refresh Cashfree vendor {} status: {}", account.getProviderVendorId(), ex.getMessage());
        }

        return mapToResponse(account);
    }

    @Transactional(readOnly = true)
    public Optional<VendorAccount> findVendorByOwnerId(UUID ownerId) {
        return vendorAccountRepository.findByTurfOwnerId(ownerId);
    }

    @Transactional(readOnly = true)
    public List<VendorStatusResponse> listAllVendorStatuses() {
        return vendorAccountRepository.findAllByOrderByCreatedAtDesc()
                .stream()
                .map(this::mapToResponse)
                .toList();
    }

    public VendorStatusResponse mapToResponse(VendorAccount account) {
        return VendorStatusResponse.builder()
                .id(account.getId())
                .ownerId(account.getTurfOwner().getId())
                .businessName(account.getTurfOwner().getBusinessName())
                .provider(account.getProvider())
                .providerVendorId(account.getProviderVendorId())
                .onboardingStatus(account.getOnboardingStatus())
                .kycStatus(account.getKycStatus())
                .settlementEligibility(account.getSettlementEligibility())
                .eligibleForAutoSplit(account.isEligibleForAutoSplit())
                .bankVerified(account.isBankVerified())
                .settlementStatus(account.getSettlementStatus())
                .scheduleOption(account.getScheduleOption())
                .rejectionReason(account.getRejectionReason())
                .createdAt(account.getCreatedAt())
                .updatedAt(account.getUpdatedAt())
                .build();
    }

    private void applyGatewayStatus(
            VendorAccount account,
            CashfreeApiClient.GatewayVendorResult gwResult,
            boolean bankUsed,
            Integer scheduleOption) {
        String raw = gwResult.status() != null ? gwResult.status().toUpperCase() : "PENDING";
        switch (raw) {
            case "ACTIVE" -> account.setOnboardingStatus(VendorOnboardingStatus.ACTIVE);
            case "BLOCKED", "INACTIVE" -> account.setOnboardingStatus(VendorOnboardingStatus.SUSPENDED);
            case "REJECTED" -> account.setOnboardingStatus(VendorOnboardingStatus.REJECTED);
            default -> account.setOnboardingStatus(VendorOnboardingStatus.PENDING);
        }

        String rawKyc = gwResult.kycStatus() != null ? gwResult.kycStatus().toUpperCase() : "PENDING";
        switch (rawKyc) {
            case "VERIFIED", "APPROVED" -> account.setKycStatus(VendorKycStatus.VERIFIED);
            case "REJECTED" -> account.setKycStatus(VendorKycStatus.REJECTED);
            default -> account.setKycStatus(VendorKycStatus.PENDING);
        }

        boolean eligible = account.getOnboardingStatus() == VendorOnboardingStatus.ACTIVE
                && account.getKycStatus() == VendorKycStatus.VERIFIED
                && gwResult.verified();

        account.setBankVerified(bankUsed && gwResult.verified());
        account.setSettlementEligibility(eligible
                ? VendorSettlementEligibility.ELIGIBLE
                : VendorSettlementEligibility.NOT_ELIGIBLE);
        account.setSettlementStatus(eligible ? "ELIGIBLE" : "PENDING");
        account.setScheduleOption(scheduleOption != null ? scheduleOption : 1);
    }

    private String normalizePhone(String primary, String fallback) {
        String candidate = notBlank(primary) ? primary : fallback;
        if (candidate == null) return "9999999999";
        String digits = candidate.replaceAll("[^0-9]", "");
        return digits.length() >= 10 ? digits.substring(digits.length() - 10) : "9999999999";
    }

    private boolean notBlank(String v) {
        return v != null && !v.isBlank();
    }
}
