package com.solapur.turf.tournament;
import com.fasterxml.jackson.annotation.JsonAlias;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.util.UUID;

@Data
public class TournamentRegistrationRequest {

    private UUID tournamentId;

    @NotNull(message = "Team ID is required")
    private UUID teamId;

    @JsonAlias({"gatewayOrderId", "razorpayOrderId", "paymentId"})
    private String paymentReference;

    private String message; // Optional message to tournament organizer
}
