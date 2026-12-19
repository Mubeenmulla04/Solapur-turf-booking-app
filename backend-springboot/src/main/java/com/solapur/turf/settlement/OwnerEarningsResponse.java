package com.solapur.turf.settlement;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class OwnerEarningsResponse {
    private UUID ownerId;
    private String businessName;
    private long totalPaidBookings;
    private BigDecimal grossBookingAmount;
    private BigDecimal totalCommissionDeducted;
    private BigDecimal netOwnerEarnings;
    private BigDecimal pendingSettlementAmount;
    private BigDecimal completedSettlementAmount;
    private BigDecimal totalRefundedAmount;
    private BigDecimal effectiveCommissionPercentage;
    private VendorStatusResponse vendorStatus;
}
