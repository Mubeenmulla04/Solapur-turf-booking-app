package com.solapur.turf.tournament;
import com.solapur.turf.payment.PaymentStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TournamentRegistrationRepository extends JpaRepository<TournamentRegistration, UUID> {
    List<TournamentRegistration> findByTournamentId(UUID tournamentId);

    @Query("SELECT r FROM TournamentRegistration r JOIN FETCH r.team t JOIN FETCH t.captain WHERE r.tournament.id = :tournamentId ORDER BY r.registrationDate ASC")
    List<TournamentRegistration> findByTournamentIdWithTeamOrderByRegistrationDateAsc(@Param("tournamentId") UUID tournamentId);

    @Query("SELECT r.tournament.id, COUNT(r) FROM TournamentRegistration r WHERE r.tournament.id IN :ids GROUP BY r.tournament.id")
    List<Object[]> countGroupedByTournamentIds(@Param("ids") Collection<UUID> ids);

    List<TournamentRegistration> findByTeamId(UUID teamId);

    Optional<TournamentRegistration> findByTournamentIdAndTeamId(UUID tournamentId, UUID teamId);

    boolean existsByTournamentIdAndTeamId(UUID tournamentId, UUID teamId);

    boolean existsByPaymentReference(String paymentReference);

    int countByTournamentIdAndPaymentStatus(UUID tournamentId, PaymentStatus status);

    long countByTournamentId(UUID tournamentId);
}
