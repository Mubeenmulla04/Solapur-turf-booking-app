package com.solapur.turf.settlement;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface SettlementRecordRepository extends JpaRepository<SettlementRecord, UUID> {

    Optional<SettlementRecord> findByProviderSettlementId(String providerSettlementId);

    Page<SettlementRecord> findByVendorTurfOwnerIdOrderByCreatedAtDesc(UUID ownerId, Pageable pageable);

    Page<SettlementRecord> findAllByOrderByCreatedAtDesc(Pageable pageable);

    List<SettlementRecord> findByVendorTurfOwnerIdOrderByCreatedAtDesc(UUID ownerId);
}
