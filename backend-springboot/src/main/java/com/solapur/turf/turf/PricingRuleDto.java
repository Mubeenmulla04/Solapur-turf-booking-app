package com.solapur.turf.turf;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;
import java.time.LocalTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class PricingRuleDto {

    private UUID id;
    private UUID turfId;

    @NotNull(message = "Start time is required")
    private LocalTime startTime;

    @NotNull(message = "End time is required")
    private LocalTime endTime;

    @Min(value = 1, message = "Day of week must be between 1 (Mon) and 7 (Sun)")
    @Max(value = 7, message = "Day of week must be between 1 (Mon) and 7 (Sun)")
    private Integer dayOfWeek;

    @NotNull(message = "Multiplier is required")
    @DecimalMin(value = "0.50", message = "Multiplier must be at least 0.50")
    @DecimalMax(value = "5.00", message = "Multiplier must not exceed 5.00")
    @Builder.Default
    private BigDecimal multiplier = BigDecimal.ONE;

    @Builder.Default
    private boolean active = true;

    @Size(max = 255, message = "Description must be 255 characters or fewer")
    private String description;
}
