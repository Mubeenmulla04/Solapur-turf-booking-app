package com.solapur.turf.commission;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CommissionSettingsResponse {
    private BigDecimal globalCommissionPercentage;
    private LocalDateTime effectiveFrom;
    private String updatedBy;
    private List<CommissionSettingItem> globalHistory;
    private List<OwnerOverrideItem> ownerOverrides;

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class CommissionSettingItem {
        private UUID id;
        private BigDecimal commissionPercentage;
        private LocalDateTime effectiveFrom;
        private boolean active;
        private String createdBy;
        private String notes;
        private LocalDateTime createdAt;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class OwnerOverrideItem {
        private UUID id;
        private UUID ownerId;
        private String ownerName;
        private String businessName;
        private BigDecimal commissionPercentage;
        private LocalDateTime effectiveFrom;
        private boolean active;
        private String createdBy;
        private String notes;
    }
}
