package com.solapur.turf.commission;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface CommissionRecordRepository extends JpaRepository<CommissionRecord, UUID> {

    Optional<CommissionRecord> findByBookingId(UUID bookingId);

    List<CommissionRecord> findByBookingIdIn(List<UUID> bookingIds);

    Page<CommissionRecord> findAllByOrderByCalculatedAtDesc(Pageable pageable);

    Page<CommissionRecord> findByOwnerIdOrderByCalculatedAtDesc(UUID ownerId, Pageable pageable);

    @Query("""
            SELECT COALESCE(SUM(c.commissionAmount), 0)
            FROM CommissionRecord c
            WHERE c.booking.paymentStatus = com.solapur.turf.payment.PaymentStatus.PAID
            """)
    BigDecimal sumPaidPlatformCommission();

    @Query("""
            SELECT COALESCE(SUM(c.ownerAmount), 0)
            FROM CommissionRecord c
            WHERE c.owner.id = :ownerId
              AND c.booking.paymentStatus = com.solapur.turf.payment.PaymentStatus.PAID
            """)
    BigDecimal sumPaidOwnerShareByOwnerId(@Param("ownerId") UUID ownerId);
}
