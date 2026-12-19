package com.solapur.turf.team;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TeamMemberRepository extends JpaRepository<TeamMember, UUID> {
    List<TeamMember> findByTeamId(UUID teamId);

    List<TeamMember> findByUserId(UUID userId);

    @Query("SELECT tm FROM TeamMember tm JOIN FETCH tm.team t JOIN FETCH t.captain WHERE tm.user.id = :userId")
    List<TeamMember> findByUserIdWithTeamAndCaptain(@Param("userId") UUID userId);

    @Query("SELECT tm FROM TeamMember tm JOIN FETCH tm.user WHERE tm.team.id = :teamId ORDER BY tm.joinedAt ASC")
    List<TeamMember> findByTeamIdWithUserOrderByJoinedAtAsc(@Param("teamId") UUID teamId);

    @Query("SELECT tm.team.id, COUNT(tm) FROM TeamMember tm WHERE tm.team.id IN :teamIds GROUP BY tm.team.id")
    List<Object[]> countMembersGroupedByTeamIds(@Param("teamIds") Collection<UUID> teamIds);

    Optional<TeamMember> findByTeamIdAndUserId(UUID teamId, UUID userId);

    boolean existsByTeamIdAndUserId(UUID teamId, UUID userId);
}
