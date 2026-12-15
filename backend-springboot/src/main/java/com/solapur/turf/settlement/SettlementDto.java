package com.solapur.turf.settlement;

import com.solapur.turf.turf.TurfOwnerDto;
import lombok.Builder;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
public class SettlementDto {
    private UUID id;
    private UUID ownerId;
    private TurfOwnerDto turfOwner;
    private LocalDate periodStart;
    private LocalDate periodEnd;
    private Integer totalBookings;
    private BigDecimal totalRevenue;
    private BigDecimal totalRefunds;
    private BigDecimal settlementAmount;
    private BigDecimal commissionAmount;
    private BigDecimal transactionFee;
    private BigDecimal gatewayFee;
    private String payoutMode;
    private SettlementStatus status;
    private String bankReference;
    private LocalDateTime generatedAt;
    private LocalDateTime processedAt;
}
