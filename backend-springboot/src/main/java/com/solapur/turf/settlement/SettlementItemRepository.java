package com.solapur.turf.settlement;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface SettlementItemRepository extends JpaRepository<SettlementItem, UUID> {
    boolean existsByBookingId(UUID bookingId);

    List<SettlementItem> findBySettlementId(UUID settlementId);
}
