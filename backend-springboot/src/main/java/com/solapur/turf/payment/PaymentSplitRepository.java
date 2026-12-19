package com.solapur.turf.payment;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface PaymentSplitRepository extends JpaRepository<PaymentSplit, UUID> {

    Optional<PaymentSplit> findByProviderOrderIdAndVendorId(String providerOrderId, UUID vendorId);

    Optional<PaymentSplit> findFirstByBookingIdOrderByCreatedAtDesc(UUID bookingId);

    List<PaymentSplit> findByBookingIdOrderByCreatedAtDesc(UUID bookingId);

    List<PaymentSplit> findByVendorTurfOwnerIdOrderByCreatedAtDesc(UUID turfOwnerId);

    Page<PaymentSplit> findAllByOrderByCreatedAtDesc(Pageable pageable);
}
