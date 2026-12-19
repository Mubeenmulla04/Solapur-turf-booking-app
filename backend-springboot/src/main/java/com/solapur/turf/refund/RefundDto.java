package com.solapur.turf.refund;

import lombok.Builder;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
public class RefundDto {
    private UUID id;
    private UUID bookingId;
    private UUID userId;
    private String bookingReference;
    private String userName;
    private String turfName;
    private BigDecimal originalAmount;
    private BigDecimal requestedAmount;
    private BigDecimal approvedAmount;
    private String refundMethod;
    private String refundType;
    private RefundStatus status;
    private String reason;
    private String rejectionReason;
    private LocalDateTime requestedAt;
    private LocalDateTime processedAt;
    private String processedBy;
    private String notes;
    private String transactionId;
    private String gatewayRefundId;
    private String gatewayStatus;
    private String provider;
    private String splitReversalStatus;
    private String splitAdjustmentReference;
}
