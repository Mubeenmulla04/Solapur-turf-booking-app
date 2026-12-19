package com.solapur.turf.team;
import com.solapur.turf.user.User;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.user.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class TeamService {

    private final TeamRepository teamRepository;
    private final UserRepository userRepository;
    private final TeamMemberRepository teamMemberRepository;

    /** Returns all teams where the user is captain OR a member. */
    @Transactional(readOnly = true)
    public List<TeamDto> getMyTeams(UUID userId) {
        List<Team> captainTeams = teamRepository.findByCaptainIdWithCaptainAndIsActiveTrue(userId);
        List<Team> memberTeams = teamMemberRepository.findByUserIdWithTeamAndCaptain(userId)
                .stream()
                .map(TeamMember::getTeam)
                .filter(Team::isActive)
                .collect(Collectors.toList());

        Map<UUID, Team> merged = new LinkedHashMap<>();
        captainTeams.forEach(t -> merged.put(t.getId(), t));
        memberTeams.forEach(t -> merged.put(t.getId(), t));

        if (merged.isEmpty()) {
            return List.of();
        }

        Map<UUID, Integer> counts = new HashMap<>();
        for (Object[] row : teamMemberRepository.countMembersGroupedByTeamIds(merged.keySet())) {
            counts.put((UUID) row[0], ((Number) row[1]).intValue());
        }

        return new ArrayList<>(merged.values())
                .stream()
                .map(t -> mapToDto(t, true, Math.max(1, counts.getOrDefault(t.getId(), 0)), null))
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public TeamDto getTeamById(UUID teamId) {
        return getTeamById(teamId, null);
    }

    @Transactional(readOnly = true)
    public TeamDto getTeamById(UUID teamId, UUID requestingUserId) {
        Team team = teamRepository.findByIdWithCaptain(teamId)
                .filter(Team::isActive)
                .orElseThrow(() -> new ApiException("Team not found", HttpStatus.NOT_FOUND));

        List<TeamMember> rawMembers = teamMemberRepository.findByTeamIdWithUserOrderByJoinedAtAsc(teamId);
        boolean isParticipant = requestingUserId != null
                && (team.getCaptain().getId().equals(requestingUserId)
                || rawMembers.stream().anyMatch(m -> m.getUser().getId().equals(requestingUserId)));

        List<TeamMemberDto> memberDtos = new ArrayList<>();
        boolean captainIncluded = false;
        for (TeamMember tm : rawMembers) {
            User memberUser = tm.getUser();
            if (memberUser.getId().equals(team.getCaptain().getId())) {
                captainIncluded = true;
            }
            memberDtos.add(TeamMemberDto.builder()
                    .userId(memberUser.getId())
                    .fullName(memberUser.getFullName())
                    .email(isParticipant ? memberUser.getEmail() : null)
                    .role(tm.getRole())
                    .joinedAt(tm.getJoinedAt())
                    .build());
        }
        if (!captainIncluded) {
            User captain = team.getCaptain();
            memberDtos.add(0, TeamMemberDto.builder()
                    .userId(captain.getId())
                    .fullName(captain.getFullName())
                    .email(isParticipant ? captain.getEmail() : null)
                    .role(TeamMemberRole.CAPTAIN)
                    .joinedAt(team.getCreatedAt())
                    .build());
        }

        return mapToDto(team, isParticipant, memberDtos.size(), memberDtos);
    }

    @Transactional
    public TeamDto createTeam(TeamDto dto) {
        String trimmedName = dto.getName() != null ? dto.getName().trim() : "";
        if (teamRepository.existsByNameIgnoreCase(trimmedName)) {
            throw new ApiException("A team with this name already exists", HttpStatus.CONFLICT);
        }

        User captain = userRepository.findById(dto.getCaptainId())
                .orElseThrow(() -> new ApiException("User/Captain not found", HttpStatus.NOT_FOUND));

        Team newTeam = Team.builder()
                .name(trimmedName)
                .captain(captain)
                .sportType(dto.getSportType())
                .city(dto.getCity().trim())
                .logoUrl(dto.getLogoUrl())
                .description(dto.getDescription())
                .isActive(true)
                .build();

        Team saved = teamRepository.save(newTeam);

        TeamMember captainMember = TeamMember.builder()
                .team(saved)
                .user(captain)
                .role(TeamMemberRole.CAPTAIN)
                .build();
        teamMemberRepository.save(captainMember);

        return getTeamById(saved.getId(), captain.getId());
    }

    @Transactional
    public TeamDto joinTeam(UUID userId, JoinTeamRequest request) {
        String code = request.getInviteCode().trim().toUpperCase(Locale.ROOT);
        Team team = teamRepository.findByInviteCodeIgnoreCaseWithCaptainAndIsActiveTrue(code)
                .orElseThrow(() -> new ApiException("Invalid invite code or team not found", HttpStatus.NOT_FOUND));

        if (team.getCaptain().getId().equals(userId)) {
            throw new ApiException("You are the captain of this team", HttpStatus.BAD_REQUEST);
        }

        if (teamMemberRepository.existsByTeamIdAndUserId(team.getId(), userId)) {
            throw new ApiException("You are already a member of this team", HttpStatus.CONFLICT);
        }

        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        TeamMember teamMember = TeamMember.builder()
                .team(team)
                .user(user)
                .role(TeamMemberRole.MEMBER)
                .build();

        teamMemberRepository.save(teamMember);
        return getTeamById(team.getId(), userId);
    }

    @Transactional
    public void leaveTeam(UUID userId, UUID teamId) {
        Team team = teamRepository.findByIdWithCaptain(teamId)
                .orElseThrow(() -> new ApiException("Team not found", HttpStatus.NOT_FOUND));

        if (team.getCaptain().getId().equals(userId)) {
            throw new ApiException("Team captain cannot leave their own team", HttpStatus.BAD_REQUEST);
        }

        TeamMember teamMember = teamMemberRepository.findByTeamIdAndUserId(teamId, userId)
                .orElseThrow(() -> new ApiException("You are not a member of this team", HttpStatus.NOT_FOUND));

        teamMemberRepository.delete(teamMember);
    }

    private TeamDto mapToDto(Team team, boolean includeInviteCode, int memberCount, List<TeamMemberDto> members) {
        return TeamDto.builder()
                .id(team.getId())
                .name(team.getName())
                .inviteCode(includeInviteCode ? team.getInviteCode() : null)
                .captainId(team.getCaptain().getId())
                .sportType(team.getSportType())
                .city(team.getCity())
                .logoUrl(team.getLogoUrl())
                .description(team.getDescription())
                .isActive(team.isActive())
                .memberCount(memberCount)
                .members(members)
                .build();
    }
}
