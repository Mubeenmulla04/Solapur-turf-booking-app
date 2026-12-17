package com.solapur.turf.team;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TeamRepository extends JpaRepository<Team, UUID> {
    List<Team> findByCaptainIdAndIsActiveTrue(UUID captainId);

    @Query("SELECT t FROM Team t JOIN FETCH t.captain WHERE t.captain.id = :captainId AND t.isActive = true")
    List<Team> findByCaptainIdWithCaptainAndIsActiveTrue(@Param("captainId") UUID captainId);

    @Query("SELECT t FROM Team t JOIN FETCH t.captain WHERE t.id = :id")
    Optional<Team> findByIdWithCaptain(@Param("id") UUID id);

    boolean existsByNameIgnoreCase(String name);

    Optional<Team> findByInviteCodeAndIsActiveTrue(String inviteCode);

    @Query("SELECT t FROM Team t JOIN FETCH t.captain WHERE UPPER(t.inviteCode) = UPPER(:inviteCode) AND t.isActive = true")
    Optional<Team> findByInviteCodeIgnoreCaseWithCaptainAndIsActiveTrue(@Param("inviteCode") String inviteCode);
}
