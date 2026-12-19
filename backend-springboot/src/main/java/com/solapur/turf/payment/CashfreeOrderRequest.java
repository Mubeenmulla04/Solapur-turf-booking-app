package com.solapur.turf.payment;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Pattern;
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
public class CashfreeOrderRequest {

    private UUID bookingId;

    /**
     * Authoritative transaction type. Server ignores client-submitted booking amounts and computes
     * booking payment totals directly from persisted Booking records.
     */
    @Builder.Default
    @Pattern(regexp = "^(BOOKING_PAYMENT|WALLET_TOPUP|OWNER_SUBSCRIPTION|TOURNAMENT_FEE)$",
            message = "Invalid transaction type")
    private String transactionType = "BOOKING_PAYMENT";

    /**
     * Used only for WALLET_TOPUP / TOURNAMENT_FEE where user picks the amount within validated bounds.
     */
    @DecimalMin(value = "1.00", message = "Amount must be at least ₹1.00")
    private BigDecimal amount;

    @Builder.Default
    @Pattern(regexp = "^(INR)$", message = "Only INR currency is supported")
    private String currency = "INR";

    private String preferredUpiMethod;
}
