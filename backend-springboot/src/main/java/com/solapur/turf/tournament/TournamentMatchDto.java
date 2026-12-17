package com.solapur.turf.tournament;

import com.solapur.turf.team.TeamDto;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.UUID;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class TournamentMatchDto {
    private UUID id;
    private UUID tournamentId;
    private int round;
    private int matchNumber;
    private TeamDto teamA;
    private TeamDto teamB;
    private UUID winnerId;
    private TeamSummary winner;
    private Integer scoreA;
    private Integer scoreB;
    private String status;
    private LocalDateTime scheduledStartTime;
    private String courtNumber;

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class TeamSummary {
        private UUID id;
        private String name;
    }
}
