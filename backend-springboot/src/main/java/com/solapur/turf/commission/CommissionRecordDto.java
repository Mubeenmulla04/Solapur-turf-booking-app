package com.solapur.turf.commission;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CommissionRecordDto {
    private UUID id;
    private UUID bookingId;
    private UUID ownerId;
    private String ownerBusinessName;
    private String turfName;
    private BigDecimal commissionPercentage;
    private BigDecimal commissionAmount;
    private BigDecimal ownerAmount;
    private BigDecimal totalAmount;
    private String currency;
    private LocalDateTime calculatedAt;
}
