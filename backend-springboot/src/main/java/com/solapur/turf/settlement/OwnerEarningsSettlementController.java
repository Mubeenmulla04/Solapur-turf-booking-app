package com.solapur.turf.settlement;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.PageResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/owners")
@PreAuthorize("hasRole('OWNER')")
@RequiredArgsConstructor
public class OwnerEarningsSettlementController {

    private final SettlementService settlementService;

    @GetMapping("/settlements")
    public ResponseEntity<ApiResponse<PageResponse<SettlementRecordDto>>> getOwnerSettlements(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getOwnerSettlementRecords(userDetails.getUser(), page, limit),
                "Owner settlement history retrieved"));
    }

    @GetMapping("/settlements/{id}")
    public ResponseEntity<ApiResponse<SettlementRecordDto>> getOwnerSettlementById(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getOwnerSettlementRecordById(userDetails.getUser(), id),
                "Settlement record retrieved"));
    }

    @GetMapping("/earnings")
    public ResponseEntity<ApiResponse<OwnerEarningsResponse>> getOwnerEarnings(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getOwnerEarnings(userDetails.getUser()),
                "Owner earnings retrieved"));
    }
}
