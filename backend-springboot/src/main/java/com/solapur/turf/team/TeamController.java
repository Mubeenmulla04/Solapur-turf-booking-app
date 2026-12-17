package com.solapur.turf.team;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.auth.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/teams")
@RequiredArgsConstructor
public class TeamController {

    private final TeamService teamService;

    @GetMapping("/my-teams")
    public ResponseEntity<ApiResponse<List<TeamDto>>> getMyTeams(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        List<TeamDto> teams = teamService.getMyTeams(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(teams, "Teams fetched successfully"));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<TeamDto>> getTeam(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UUID requestingUserId = userDetails != null ? userDetails.getUser().getId() : null;
        TeamDto team = teamService.getTeamById(id, requestingUserId);
        return ResponseEntity.ok(ApiResponse.success(team, "Team fetched successfully"));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<TeamDto>> createTeam(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody TeamDto data) {
        data.setCaptainId(userDetails.getUser().getId());
        TeamDto created = teamService.createTeam(data);
        return ResponseEntity.ok(ApiResponse.success(created, "Team created successfully"));
    }

    @PostMapping("/join")
    public ResponseEntity<ApiResponse<TeamDto>> joinTeam(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody JoinTeamRequest request) {
        TeamDto joined = teamService.joinTeam(userDetails.getUser().getId(), request);
        return ResponseEntity.ok(ApiResponse.success(joined, "Successfully joined the team"));
    }

    @DeleteMapping("/{id}/leave")
    public ResponseEntity<ApiResponse<Object>> leaveTeam(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        teamService.leaveTeam(userDetails.getUser().getId(), id);
        return ResponseEntity.ok(ApiResponse.success(null, "Successfully left the team"));
    }
}
