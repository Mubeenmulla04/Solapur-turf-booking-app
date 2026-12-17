package com.solapur.turf.turf;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/turfs/{turfId}/pricing-rules")
@RequiredArgsConstructor
@PreAuthorize("hasRole('OWNER')")
public class PricingRuleController {

    private final PricingRuleService pricingRuleService;

    /** GET /api/turfs/{turfId}/pricing-rules — owner views their own rules only */
    @GetMapping
    public ResponseEntity<ApiResponse<List<PricingRuleDto>>> getRules(
            @PathVariable UUID turfId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                pricingRuleService.getRules(turfId, userDetails.getUser().getId()),
                "Rules fetched"));
    }

    /** POST /api/turfs/{turfId}/pricing-rules — owner adds a pricing rule */
    @PostMapping
    public ResponseEntity<ApiResponse<PricingRuleDto>> addRule(
            @PathVariable UUID turfId,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody PricingRuleDto ruleRequest) {
        return ResponseEntity.ok(ApiResponse.success(
                pricingRuleService.addRule(turfId, userDetails.getUser().getId(), ruleRequest),
                "Rule added"));
    }

    /** DELETE /api/turfs/{turfId}/pricing-rules/{ruleId} — owner deletes their rule */
    @DeleteMapping("/{ruleId}")
    public ResponseEntity<ApiResponse<Object>> deleteRule(
            @PathVariable UUID turfId,
            @PathVariable UUID ruleId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        pricingRuleService.deleteRule(turfId, ruleId, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(null, "Rule deleted"));
    }
}
