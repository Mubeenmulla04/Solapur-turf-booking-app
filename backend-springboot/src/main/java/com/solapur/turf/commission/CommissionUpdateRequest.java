package com.solapur.turf.commission;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CommissionUpdateRequest {

    @NotNull(message = "Commission percentage is required")
    @DecimalMin(value = "0.00", message = "Commission percentage cannot be negative")
    @DecimalMax(value = "50.00", message = "Commission percentage cannot exceed 50.00%")
    private BigDecimal commissionPercentage;

    private LocalDateTime effectiveFrom;

    @Size(max = 500, message = "Notes must be 500 characters or fewer")
    private String notes;
}
