package com.solapur.turf.settlement;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@RestController
@RequestMapping("/api/settlement")
@RequiredArgsConstructor
public class SettlementController {

    private final SettlementService settlementService;
    private final TurfOwnerRepository turfOwnerRepository;
    private final TimeProvider timeProvider;

    @GetMapping("/pending")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<List<SettlementDto>>> getPendingSettlements() {
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getPendingSettlements(), "Pending settlements fetched successfully"));
    }

    @GetMapping("/admin/all")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<List<SettlementDto>>> getAllSettlements() {
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getAllSettlements(), "Settlement history fetched successfully"));
    }

    @GetMapping("/owner")
    public ResponseEntity<ApiResponse<List<SettlementDto>>> getOwnerSettlements(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        Optional<TurfOwner> ownerOpt = turfOwnerRepository.findByUserId(userDetails.getUser().getId());
        if (ownerOpt.isEmpty()) {
            return ResponseEntity.ok(ApiResponse.success(Collections.emptyList(), "No TurfOwner profile found"));
        }
        return ResponseEntity.ok(ApiResponse.success(
                settlementService.getOwnerSettlements(ownerOpt.get().getId()),
                "Owner settlements fetched successfully"));
    }

    @PostMapping("/generate")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<List<SettlementDto>>> generateSettlements(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate) {
        LocalDate end = endDate != null ? endDate : timeProvider.today();
        LocalDate start = startDate != null ? startDate : end.minusDays(30);
        List<SettlementDto> generated = settlementService.generateSettlementsForPeriod(start, end);
        return ResponseEntity.ok(ApiResponse.success(generated, "Settlements generated for period"));
    }

    @PostMapping("/{id}/mark-processed")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<SettlementDto>> markAsProcessed(
            @PathVariable UUID id,
            @RequestBody Map<String, String> data) {
        SettlementDto updated = settlementService.markAsProcessed(id, data);
        return ResponseEntity.ok(ApiResponse.success(updated, "Settlement marked as processed successfully"));
    }
}
