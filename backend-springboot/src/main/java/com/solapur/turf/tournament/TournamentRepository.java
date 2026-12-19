package com.solapur.turf.tournament;
import com.solapur.turf.turf.SportType;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TournamentRepository extends JpaRepository<Tournament, UUID> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT t FROM Tournament t WHERE t.id = :id")
    Optional<Tournament> findByIdForUpdate(@Param("id") UUID id);

    @Query("SELECT t FROM Tournament t LEFT JOIN FETCH t.turf WHERE t.id = :id")
    Optional<Tournament> findByIdWithTurf(@Param("id") UUID id);

    @EntityGraph(attributePaths = {"turf"})
    List<Tournament> findByTournamentStatusNot(TournamentStatus status);

    @EntityGraph(attributePaths = {"turf"})
    List<Tournament> findByCreatorId(UUID creatorId);

    @EntityGraph(attributePaths = {"turf"})
    List<Tournament> findByRegistrationStatus(RegistrationStatus status);

    @EntityGraph(attributePaths = {"turf"})
    List<Tournament> findByTournamentStatus(TournamentStatus status);

    @EntityGraph(attributePaths = {"turf"})
    List<Tournament> findBySportType(SportType sportType);
}
