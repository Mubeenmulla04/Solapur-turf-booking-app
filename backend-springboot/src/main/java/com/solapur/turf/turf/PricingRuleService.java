package com.solapur.turf.turf;

import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.AuthorizationUtil;
import com.solapur.turf.common.ResourceNotFoundException;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PricingRuleService {

    private final DynamicPricingRuleRepository repository;
    private final AuthorizationUtil authorizationUtil;

    @Transactional(readOnly = true)
    public List<PricingRuleDto> getRules(UUID turfId, UUID ownerUserId) {
        authorizationUtil.requireTurfOwnership(turfId, ownerUserId);
        return repository.findByTurfIdAndIsActiveTrue(turfId)
                .stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional
    public PricingRuleDto addRule(UUID turfId, UUID ownerUserId, PricingRuleDto request) {
        TurfListing turf = authorizationUtil.requireTurfOwnership(turfId, ownerUserId);

        if (!request.getStartTime().isBefore(request.getEndTime())) {
            throw new ApiException("Start time must be before end time", HttpStatus.BAD_REQUEST);
        }

        DynamicPricingRule rule = DynamicPricingRule.builder()
                .turf(turf)
                .startTime(request.getStartTime())
                .endTime(request.getEndTime())
                .dayOfWeek(request.getDayOfWeek())
                .multiplier(request.getMultiplier())
                .isActive(true)
                .description(request.getDescription() != null ? request.getDescription().trim() : null)
                .build();

        return toDto(repository.save(rule));
    }

    @Transactional
    public void deleteRule(UUID turfId, UUID ruleId, UUID ownerUserId) {
        DynamicPricingRule rule = repository.findById(ruleId)
                .orElseThrow(() -> new ResourceNotFoundException("PricingRule", "id", ruleId));

        authorizationUtil.requirePricingRuleOwnership(rule, ownerUserId);

        if (!rule.getTurf().getId().equals(turfId)) {
            throw new ResourceNotFoundException("PricingRule", "id", ruleId);
        }

        repository.delete(rule);
    }

    private PricingRuleDto toDto(DynamicPricingRule rule) {
        return PricingRuleDto.builder()
                .id(rule.getId())
                .turfId(rule.getTurf() != null ? rule.getTurf().getId() : null)
                .startTime(rule.getStartTime())
                .endTime(rule.getEndTime())
                .dayOfWeek(rule.getDayOfWeek())
                .multiplier(rule.getMultiplier())
                .active(rule.isActive())
                .description(rule.getDescription())
                .build();
    }
}
