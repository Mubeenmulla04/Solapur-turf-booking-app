package com.solapur.turf.tournament;
import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.common.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/tournaments")
@RequiredArgsConstructor
public class TournamentController {

    private final TournamentService tournamentService;

    @GetMapping
    public ResponseEntity<ApiResponse<List<TournamentDto>>> getTournaments(
            @RequestParam(required = false) Integer limit,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String sport) {
        List<TournamentDto> tournaments;

        if (status != null && !status.isEmpty()) {
            tournaments = tournamentService.getTournamentsByStatus(status.toUpperCase());
        } else if (sport != null && !sport.isEmpty()) {
            tournaments = tournamentService.getTournamentsBySport(sport.toUpperCase());
        } else {
            tournaments = tournamentService.getActiveTournaments();
        }

        if (limit != null && limit > 0 && tournaments.size() > limit) {
            tournaments = tournaments.subList(0, limit);
        }

        return ResponseEntity.ok(ApiResponse.success(tournaments, "Tournaments fetched successfully"));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<TournamentDto>> getTournament(@PathVariable UUID id) {
        TournamentDto tournament = tournamentService.getTournamentById(id);
        return ResponseEntity.ok(ApiResponse.success(tournament, "Tournament fetched successfully"));
    }

    @PostMapping
    @PreAuthorize("hasAnyRole('ADMIN', 'OWNER')")
    public ResponseEntity<ApiResponse<TournamentDto>> createTournament(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody TournamentDto data) {
        TournamentDto created = tournamentService.createTournament(
                data, userDetails.getUser().getId(), userDetails.getUser().getRole());
        return ResponseEntity.ok(ApiResponse.created(created, "Tournament created successfully"));
    }

    @PostMapping("/{id}/generate-bracket")
    @PreAuthorize("hasAnyRole('ADMIN', 'OWNER')")
    public ResponseEntity<ApiResponse<List<TournamentMatchDto>>> generateBracket(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getUser().getRole() == UserRole.ADMIN;
        List<TournamentMatchDto> matches = tournamentService.generateKnockoutBracket(
                id, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(matches, "Bracket generated successfully"));
    }

    @GetMapping("/{id}/matches")
    public ResponseEntity<ApiResponse<List<TournamentMatchDto>>> getMatches(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success(tournamentService.getMatches(id), "Matches fetched"));
    }

    @GetMapping("/{id}/registrations")
    public ResponseEntity<ApiResponse<List<TournamentRegistrationDto>>> getRegistrations(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success(
                tournamentService.getRegisteredTeams(id), "Registered teams fetched successfully"));
    }

    @PostMapping("/{id}/register")
    public ResponseEntity<ApiResponse<TournamentRegistrationDto>> registerTeam(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody TournamentRegistrationRequest request) {
        request.setTournamentId(id);
        TournamentRegistrationDto reg = tournamentService.registerTeam(userDetails.getUser().getId(), request);
        return ResponseEntity.ok(ApiResponse.success(reg, "Team registered successfully"));
    }

    @PostMapping("/{id}/matches/{matchId}/score")
    @PreAuthorize("hasAnyRole('ADMIN', 'OWNER')")
    public ResponseEntity<ApiResponse<TournamentMatchDto>> updateScore(
            @PathVariable UUID id,
            @PathVariable UUID matchId,
            @RequestParam Integer scoreA,
            @RequestParam Integer scoreB,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getUser().getRole() == UserRole.ADMIN;
        TournamentMatchDto updated = tournamentService.updateMatchResult(
                id, matchId, scoreA, scoreB, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(updated, "Score updated"));
    }
}
