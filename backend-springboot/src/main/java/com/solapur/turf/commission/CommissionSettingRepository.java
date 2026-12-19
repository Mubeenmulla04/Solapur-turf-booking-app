package com.solapur.turf.commission;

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
public interface CommissionSettingRepository extends JpaRepository<CommissionSetting, UUID> {

    @Query("""
            SELECT c FROM CommissionSetting c
            WHERE c.isActive = true AND c.effectiveFrom <= :now
            ORDER BY c.effectiveFrom DESC, c.createdAt DESC
            """)
    List<CommissionSetting> findActiveEffective(@Param("now") LocalDateTime now);

    @Query("""
            SELECT c FROM CommissionSetting c
            WHERE c.isActive = true
            ORDER BY c.effectiveFrom DESC, c.createdAt DESC
            """)
    List<CommissionSetting> findAllActiveOrdered();

    List<CommissionSetting> findAllByOrderByEffectiveFromDescCreatedAtDesc();

    @Modifying
    @Query("UPDATE CommissionSetting c SET c.isActive = false WHERE c.isActive = true")
    int deactivateAllActive();
}
