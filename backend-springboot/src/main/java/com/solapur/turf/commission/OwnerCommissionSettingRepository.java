package com.solapur.turf.commission;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

@Repository
public interface OwnerCommissionSettingRepository extends JpaRepository<OwnerCommissionSetting, UUID> {

    @Query("""
            SELECT c FROM OwnerCommissionSetting c
            JOIN FETCH c.owner o
            WHERE o.id = :ownerId AND c.isActive = true AND c.effectiveFrom <= :now
            ORDER BY c.effectiveFrom DESC, c.createdAt DESC
            """)
    List<OwnerCommissionSetting> findActiveEffectiveForOwner(
            @Param("ownerId") UUID ownerId,
            @Param("now") LocalDateTime now);

    @Query("""
            SELECT c FROM OwnerCommissionSetting c
            JOIN FETCH c.owner o
            LEFT JOIN FETCH o.user
            WHERE c.isActive = true
            ORDER BY c.createdAt DESC
            """)
    List<OwnerCommissionSetting> findAllActiveOverrides();

    List<OwnerCommissionSetting> findByOwnerIdOrderByEffectiveFromDescCreatedAtDesc(UUID ownerId);

    @Modifying
    @Query("UPDATE OwnerCommissionSetting c SET c.isActive = false WHERE c.owner.id = :ownerId AND c.isActive = true")
    int deactivateAllActiveForOwner(@Param("ownerId") UUID ownerId);
}
