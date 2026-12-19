package com.solapur.turf.tournament;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TournamentMatchRepository extends JpaRepository<TournamentMatch, UUID> {
    List<TournamentMatch> findByTournamentIdOrderByRoundAscMatchNumberAsc(UUID tournamentId);

    @Query("SELECT m FROM TournamentMatch m LEFT JOIN FETCH m.teamA LEFT JOIN FETCH m.teamB LEFT JOIN FETCH m.winner " +
           "WHERE m.tournament.id = :tournamentId ORDER BY m.round ASC, m.matchNumber ASC")
    List<TournamentMatch> findByTournamentIdWithTeamsOrderByRoundAscMatchNumberAsc(@Param("tournamentId") UUID tournamentId);

    @Query("SELECT m FROM TournamentMatch m JOIN FETCH m.tournament LEFT JOIN FETCH m.teamA LEFT JOIN FETCH m.teamB LEFT JOIN FETCH m.winner " +
           "WHERE m.id = :matchId")
    Optional<TournamentMatch> findByIdWithTeamsAndTournament(@Param("matchId") UUID matchId);

    boolean existsByTournamentId(UUID tournamentId);
}
