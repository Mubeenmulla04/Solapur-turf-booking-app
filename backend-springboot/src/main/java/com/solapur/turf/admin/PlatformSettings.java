package com.solapur.turf.admin;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.solapur.turf.common.BaseEntity;
import jakarta.persistence.*;
import jakarta.validation.constraints.*;
import lombok.*;
import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "platform_settings")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PlatformSettings extends BaseEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @NotBlank(message = "Platform name is required")
    @Size(max = 100, message = "Platform name must be at most 100 characters")
    @Column(nullable = false)
    @Builder.Default
    @JsonProperty("platformName")
    private String platformName = "Solapur Turf";

    @NotNull(message = "Platform commission percentage is required")
    @DecimalMin(value = "0.0", message = "Commission percentage cannot be negative")
    @DecimalMax(value = "50.0", message = "Commission percentage cannot exceed 50%")
    @Column(nullable = false)
    @Builder.Default
    @JsonProperty("commissionPercent")
    private BigDecimal platformFeePercentage = BigDecimal.valueOf(10.0);

    @NotNull(message = "Partial advance amount is required")
    @DecimalMin(value = "0.0", message = "Partial advance amount cannot be negative")
    @Column(nullable = false)
    @Builder.Default
    @JsonProperty("partialAdvanceAmount")
    private BigDecimal partialAdvanceAmount = BigDecimal.ZERO;

    @NotNull(message = "Minimum cancellation hours is required")
    @Min(value = 0, message = "Minimum cancellation hours cannot be negative")
    @Max(value = 168, message = "Minimum cancellation hours cannot exceed 168")
    @Column(nullable = false)
    @Builder.Default
    private Integer minimumCancellationHours = 2;

    @NotNull(message = "Maximum advance booking days is required")
    @Min(value = 1, message = "Maximum advance booking days must be at least 1")
    @Max(value = 365, message = "Maximum advance booking days cannot exceed 365")
    @Column(nullable = false)
    @Builder.Default
    private Integer maximumAdvanceBookingDays = 30;

    @NotNull(message = "Max bookings per user is required")
    @Min(value = 1, message = "Max bookings per user must be at least 1")
    @Max(value = 100, message = "Max bookings per user cannot exceed 100")
    @Column(name = "max_bookings_per_user", nullable = false, columnDefinition = "integer default 5")
    @Builder.Default
    @JsonProperty("maxBookingsPerUser")
    private Integer maxBookingsPerUser = 5;

    @NotBlank(message = "Support email is required")
    @Email(message = "Support email must be valid")
    @Column(nullable = false)
    @Builder.Default
    @JsonProperty("supportEmail")
    private String supportEmail = "support@solapurturf.com";

    @NotBlank(message = "Support contact is required")
    @Size(max = 30, message = "Support contact must be at most 30 characters")
    @Column(nullable = false)
    @Builder.Default
    @JsonProperty("supportContact")
    private String supportContact = "+91 9876543210";

    @Column(name = "is_maintenance_mode", nullable = false)
    @Builder.Default
    @JsonProperty("maintenanceMode")
    private boolean isMaintenanceMode = false;
}
