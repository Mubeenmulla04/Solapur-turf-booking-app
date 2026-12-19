package com.solapur.turf.settlement;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SettlementRecordDto {
    private UUID id;
    private UUID ownerId;
    private String ownerBusinessName;
    private String providerVendorId;
    private String providerSettlementId;
    private BigDecimal settlementAmount;
    private CashfreeSettlementStatus settlementStatus;
    private LocalDateTime settlementDate;
    private String utr;
    private LocalDate periodStart;
    private LocalDate periodEnd;
    private LocalDateTime createdAt;
}
