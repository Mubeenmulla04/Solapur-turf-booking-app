package com.solapur.turf.commission;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.PageResponse;
import com.solapur.turf.payment.CashfreeOrderResponse;
import com.solapur.turf.payment.CashfreePaymentService;
import com.solapur.turf.settlement.SettlementRecordDto;
import com.solapur.turf.settlement.SettlementService;
import com.solapur.turf.settlement.VendorOnboardingService;
import com.solapur.turf.settlement.VendorStatusResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/admin")
@PreAuthorize("hasRole('ADMIN')")
@RequiredArgsConstructor
public class CommissionAdminController {

    private final CommissionCalculationService commissionCalculationService;
    private final CashfreePaymentService cashfreePaymentService;
    private final SettlementService settlementService;
    private final VendorOnboardingService vendorOnboardingService;

    @GetMapping("/payments")
    public ResponseEntity<ApiResponse<PageResponse<CashfreeOrderResponse>>> getAdminPayments(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit) {
        return ResponseEntity.ok(ApiResponse.success(
                cashfreePaymentService.listOrdersForAdmin(page, limit),
                "Payment orders retrieved"));
    }

    @GetMapping("/settlements")
    public ResponseEntity<ApiResponse<PageResponse<SettlementRecordDto>>> getAdminSettlements(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit) {
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getAdminSettlementRecords(page, limit),
                "Settlement records retrieved"));
    }

    @GetMapping("/vendors")
    public ResponseEntity<ApiResponse<List<VendorStatusResponse>>> getAdminVendors() {
        return ResponseEntity.ok(ApiResponse.success(
                vendorOnboardingService.listAllVendorStatuses(),
                "Easy Split vendor statuses retrieved"));
    }

    @GetMapping("/commissions")
    public ResponseEntity<ApiResponse<PageResponse<CommissionRecordDto>>> getCommissionRecords(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit) {
        Page<CommissionRecordDto> mapped = commissionCalculationService
                .getCommissionRecords(PageRequest.of(Math.max(0, page - 1), Math.max(1, limit)))
                .map(this::mapRecordToDto);
        return ResponseEntity.ok(ApiResponse.success(new PageResponse<>(mapped), "Commission records retrieved"));
    }

    @GetMapping("/commission-settings")
    public ResponseEntity<ApiResponse<CommissionSettingsResponse>> getCommissionSettings() {
        return ResponseEntity.ok(ApiResponse.success(buildSettingsResponse(), "Commission settings retrieved"));
    }

    @PutMapping("/commission-settings")
    public ResponseEntity<ApiResponse<CommissionSettingsResponse>> updateGlobalCommission(
            @Valid @RequestBody CommissionUpdateRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        commissionCalculationService.updateGlobalCommission(
                request.getCommissionPercentage(),
                request.getEffectiveFrom(),
                userDetails.getUser().getId(),
                userDetails.getUser().getEmail(),
                request.getNotes());
        return ResponseEntity.ok(ApiResponse.success(
                buildSettingsResponse(),
                "Global platform commission updated to " + request.getCommissionPercentage() + "%"));
    }

    @PutMapping("/owners/{ownerId}/commission-settings")
    public ResponseEntity<ApiResponse<CommissionSettingsResponse.OwnerOverrideItem>> updateOwnerCommission(
            @PathVariable UUID ownerId,
            @Valid @RequestBody CommissionUpdateRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        OwnerCommissionSetting saved = commissionCalculationService.updateOwnerCommission(
                ownerId,
                request.getCommissionPercentage(),
                request.getEffectiveFrom(),
                userDetails.getUser().getId(),
                userDetails.getUser().getEmail(),
                request.getNotes());
        return ResponseEntity.ok(ApiResponse.success(
                mapOverrideToItem(saved),
                "Owner commission override updated"));
    }

    @DeleteMapping("/owners/{ownerId}/commission-settings")
    public ResponseEntity<ApiResponse<Void>> clearOwnerCommissionOverride(
            @PathVariable UUID ownerId,
            @RequestParam(required = false) String notes,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        commissionCalculationService.clearOwnerCommissionOverride(
                ownerId,
                userDetails.getUser().getId(),
                userDetails.getUser().getEmail(),
                notes);
        return ResponseEntity.ok(ApiResponse.success(null, "Owner commission override cleared"));
    }

    private CommissionSettingsResponse buildSettingsResponse() {
        List<CommissionSetting> history = commissionCalculationService.getGlobalCommissionHistory();
        CommissionSetting active = history.stream().filter(CommissionSetting::isActive).findFirst().orElse(null);
        List<CommissionSettingsResponse.CommissionSettingItem> historyItems = history.stream()
                .map(s -> CommissionSettingsResponse.CommissionSettingItem.builder()
                        .id(s.getId())
                        .commissionPercentage(s.getGlobalCommissionPercentage())
                        .effectiveFrom(s.getEffectiveFrom())
                        .active(s.isActive())
                        .createdBy(s.getCreatedBy())
                        .notes(s.getNotes())
                        .createdAt(s.getCreatedAt())
                        .build())
                .toList();

        List<CommissionSettingsResponse.OwnerOverrideItem> overrides = commissionCalculationService
                .getActiveOwnerOverrides()
                .stream()
                .map(this::mapOverrideToItem)
                .toList();

        return CommissionSettingsResponse.builder()
                .globalCommissionPercentage(commissionCalculationService.getActiveGlobalCommissionPercentage())
                .effectiveFrom(active != null ? active.getEffectiveFrom() : null)
                .updatedBy(active != null ? active.getCreatedBy() : "SYSTEM")
                .globalHistory(historyItems)
                .ownerOverrides(overrides)
                .build();
    }

    private CommissionSettingsResponse.OwnerOverrideItem mapOverrideToItem(OwnerCommissionSetting s) {
        String ownerName = s.getOwner() != null && s.getOwner().getUser() != null
                ? s.getOwner().getUser().getFullName()
                : null;
        return CommissionSettingsResponse.OwnerOverrideItem.builder()
                .id(s.getId())
                .ownerId(s.getOwner() != null ? s.getOwner().getId() : null)
                .ownerName(ownerName)
                .businessName(s.getOwner() != null ? s.getOwner().getBusinessName() : null)
                .commissionPercentage(s.getCommissionPercentage())
                .effectiveFrom(s.getEffectiveFrom())
                .active(s.isActive())
                .createdBy(s.getCreatedBy())
                .notes(s.getNotes())
                .build();
    }

    private CommissionRecordDto mapRecordToDto(CommissionRecord record) {
        return CommissionRecordDto.builder()
                .id(record.getId())
                .bookingId(record.getBooking() != null ? record.getBooking().getId() : null)
                .ownerId(record.getOwner() != null ? record.getOwner().getId() : null)
                .ownerBusinessName(record.getOwner() != null ? record.getOwner().getBusinessName() : null)
                .turfName(record.getBooking() != null && record.getBooking().getTurf() != null
                        ? record.getBooking().getTurf().getName()
                        : null)
                .commissionPercentage(record.getCommissionPercentage())
                .commissionAmount(record.getCommissionAmount())
                .ownerAmount(record.getOwnerAmount())
                .totalAmount(record.getTotalAmount())
                .currency(record.getCurrency())
                .calculatedAt(record.getCalculatedAt())
                .build();
    }
}
