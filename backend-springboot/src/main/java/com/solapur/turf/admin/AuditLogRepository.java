package com.solapur.turf.admin;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

@Repository
public interface AuditLogRepository extends JpaRepository<AuditLog, UUID> {
    List<AuditLog> findTop100ByOrderByTimestampDesc();

    List<AuditLog> findByTimestampAfterOrderByTimestampDesc(LocalDateTime timestamp);

    @Query("SELECT a.ipAddress FROM AuditLog a WHERE a.timestamp >= :since AND a.ipAddress IS NOT NULL GROUP BY a.ipAddress HAVING COUNT(a) > :threshold")
    List<String> findHighFrequencyIps(@Param("since") LocalDateTime since, @Param("threshold") long threshold);

    Page<AuditLog> findAllByOrderByTimestampDesc(Pageable pageable);

    Page<AuditLog> findByUserIdOrderByTimestampDesc(UUID userId, Pageable pageable);

    Page<AuditLog> findByActorOrderByTimestampDesc(String actor, Pageable pageable);

    Page<AuditLog> findByActionOrderByTimestampDesc(String action, Pageable pageable);

    Page<AuditLog> findByTimestampBetween(LocalDateTime start, LocalDateTime end, Pageable pageable);
}
