package com.solapur.turf.payment;

public enum PaymentOrderStatus {
    CREATED,
    PENDING,
    SUCCESS,
    FAILED,
    CANCELLED,
    REFUND_PENDING,
    PARTIALLY_REFUNDED,
    REFUNDED;

    public boolean canTransitionTo(PaymentOrderStatus target) {
        if (this == target) {
            return true;
        }
        return switch (this) {
            case CREATED -> target == PENDING || target == SUCCESS || target == FAILED || target == CANCELLED;
            case PENDING -> target == SUCCESS || target == FAILED || target == CANCELLED;
            case SUCCESS -> target == REFUND_PENDING || target == PARTIALLY_REFUNDED || target == REFUNDED;
            case FAILED, CANCELLED -> target == PENDING; // Retry order flow if gateway reactivates
            case REFUND_PENDING -> target == PARTIALLY_REFUNDED || target == REFUNDED || target == SUCCESS;
            case PARTIALLY_REFUNDED -> target == REFUND_PENDING || target == REFUNDED;
            case REFUNDED -> false;
        };
    }

    public static PaymentOrderStatus fromCashfreeOrderStatus(String raw) {
        if (raw == null || raw.isBlank()) {
            return PENDING;
        }
        return switch (raw.trim().toUpperCase()) {
            case "PAID" -> SUCCESS;
            case "ACTIVE" -> PENDING;
            case "EXPIRED", "TERMINATED" -> CANCELLED;
            case "FAILED" -> FAILED;
            default -> PENDING;
        };
    }
}
