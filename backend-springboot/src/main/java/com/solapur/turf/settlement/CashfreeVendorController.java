package com.solapur.turf.settlement;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/owners/cashfree")
@PreAuthorize("hasRole('OWNER')")
@RequiredArgsConstructor
public class CashfreeVendorController {

    private final VendorOnboardingService vendorOnboardingService;

    @PostMapping("/onboard")
    public ResponseEntity<ApiResponse<VendorStatusResponse>> onboardVendor(
            @Valid @RequestBody(required = false) VendorOnboardingRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        VendorStatusResponse response = vendorOnboardingService.onboardOwnerVendor(userDetails.getUser(), request);
        return ResponseEntity.ok(ApiResponse.success(response, "Cashfree Easy Split vendor onboarding updated"));
    }

    @GetMapping("/status")
    public ResponseEntity<ApiResponse<VendorStatusResponse>> getVendorStatus(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        VendorStatusResponse response = vendorOnboardingService.refreshAndGetStatus(userDetails.getUser());
        return ResponseEntity.ok(ApiResponse.success(response, "Cashfree Easy Split vendor status retrieved"));
    }
}
