package com.solapur.turf.refund;

import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface RefundRepository extends JpaRepository<Refund, UUID> {

    List<Refund> findByUserIdOrderByRequestedAtDesc(UUID userId);

    Page<Refund> findByUserIdOrderByRequestedAtDesc(UUID userId, Pageable pageable);

    List<Refund> findByBookingId(UUID bookingId);

    Optional<Refund> findByIdempotencyKey(String idempotencyKey);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from Refund r where r.id = :id")
    Optional<Refund> findByIdForUpdate(@Param("id") UUID id);

    Page<Refund> findByStatusOrderByRequestedAtDesc(RefundStatus status, Pageable pageable);

    @Query("SELECT r FROM Refund r WHERE (:status IS NULL OR r.status = :status) " +
           "AND (:startDate IS NULL OR r.requestedAt >= :startDate) " +
           "AND (:endDate IS NULL OR r.requestedAt <= :endDate) " +
           "ORDER BY r.requestedAt DESC")
    Page<Refund> findWithFilters(@Param("status") RefundStatus status,
                                 @Param("startDate") LocalDateTime startDate,
                                 @Param("endDate") LocalDateTime endDate,
                                 Pageable pageable);

    @Query("SELECT COUNT(r) FROM Refund r WHERE r.status = :status")
    long countByStatus(@Param("status") RefundStatus status);

    @Query("SELECT COALESCE(SUM(r.approvedAmount), 0) FROM Refund r WHERE r.status = com.solapur.turf.refund.RefundStatus.PROCESSED")
    BigDecimal sumProcessedRefunds();

    @Query("SELECT COALESCE(SUM(r.approvedAmount), 0) FROM Refund r WHERE r.booking.id = :bookingId " +
           "AND r.status IN (com.solapur.turf.refund.RefundStatus.APPROVED, com.solapur.turf.refund.RefundStatus.PROCESSED)")
    BigDecimal sumCommittedRefundsByBookingId(@Param("bookingId") UUID bookingId);

    @Query("SELECT COALESCE(SUM(r.approvedAmount), 0) FROM Refund r WHERE r.booking.id = :bookingId " +
           "AND r.status = com.solapur.turf.refund.RefundStatus.PROCESSED")
    BigDecimal sumProcessedByBookingId(@Param("bookingId") UUID bookingId);

    @Query("SELECT r FROM Refund r WHERE r.status = com.solapur.turf.refund.RefundStatus.REQUESTED ORDER BY r.requestedAt ASC")
    List<Refund> findPendingRefunds();
}
