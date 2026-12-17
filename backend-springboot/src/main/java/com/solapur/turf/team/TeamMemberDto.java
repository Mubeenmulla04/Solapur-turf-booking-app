package com.solapur.turf.team;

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
public class TeamMemberDto {
    private UUID userId;
    private String fullName;
    private String email;
    private TeamMemberRole role;
    private LocalDateTime joinedAt;
}
