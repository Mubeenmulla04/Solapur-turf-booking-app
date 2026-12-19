package com.solapur.turf.settlement;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface VendorAccountRepository extends JpaRepository<VendorAccount, UUID> {

    Optional<VendorAccount> findByTurfOwnerId(UUID turfOwnerId);

    Optional<VendorAccount> findByProviderVendorId(String providerVendorId);

    List<VendorAccount> findAllByOrderByCreatedAtDesc();
}
