package com.solapur.turf.tournament;
import com.fasterxml.jackson.annotation.JsonAlias;
import com.solapur.turf.turf.SportType;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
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
public class TournamentDto {
    private UUID id;

    @NotBlank(message = "Tournament name is required")
    private String name;

    private String description;
    private UUID turfId;

    @JsonAlias("turf_name")
    private String turfName;

    private UUID creatorId;
    private String creatorType;

    @NotNull(message = "Sport type is required")
    private SportType sportType;

    @NotNull(message = "Tournament format is required")
    private TournamentFormat format;

    @Min(value = 2, message = "Maximum teams must be at least 2")
    @Max(value = 128, message = "Maximum teams cannot exceed 128")
    private int maxTeams;

    @JsonAlias("registered_teams")
    private int registeredTeams;

    @JsonAlias("entryFee")
    private BigDecimal entryFeePerTeam;

    @JsonAlias("prizePool")
    private BigDecimal prizePoolWinner;

    private BigDecimal prizePoolRunnerUp;

    @NotNull(message = "Start date is required")
    private LocalDate startDate;

    @NotNull(message = "End date is required")
    private LocalDate endDate;

    private LocalDateTime registrationDeadline;
    private RegistrationStatus registrationStatus;
    private TournamentStatus tournamentStatus;
    private String bannerUrl;
}
