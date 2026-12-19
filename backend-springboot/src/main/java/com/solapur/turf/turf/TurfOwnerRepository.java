package com.solapur.turf.turf;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TurfOwnerRepository extends JpaRepository<TurfOwner, UUID> {
    Optional<TurfOwner> findByUserId(UUID userId);
    List<TurfOwner> findByVerificationStatus(VerificationStatus status);
    long countByVerificationStatus(VerificationStatus status);

    @Modifying
    @Query("UPDATE TurfOwner o SET o.subscriptionStatus = 'EXPIRED' " +
           "WHERE (o.subscriptionStatus IS NULL OR UPPER(o.subscriptionStatus) = 'TRIAL') " +
           "AND o.trialEndsAt IS NOT NULL AND o.trialEndsAt <= :now")
    int expireTrialsBefore(@Param("now") LocalDateTime now);

    @Modifying
    @Query("UPDATE TurfOwner o SET o.subscriptionStatus = 'EXPIRED' " +
           "WHERE UPPER(o.subscriptionStatus) = 'ACTIVE' " +
           "AND o.subscriptionExpiresAt IS NOT NULL AND o.subscriptionExpiresAt <= :now")
    int expireSubscriptionsBefore(@Param("now") LocalDateTime now);
}
