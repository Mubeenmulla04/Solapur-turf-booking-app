package com.solapur.turf.payment;

import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface PaymentOrderRepository extends JpaRepository<PaymentOrder, UUID> {

    Optional<PaymentOrder> findByProviderOrderId(String providerOrderId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT p FROM PaymentOrder p WHERE p.providerOrderId = :orderId")
    Optional<PaymentOrder> findByProviderOrderIdForUpdate(@Param("orderId") String providerOrderId);

    Optional<PaymentOrder> findByUserIdAndIdempotencyKey(UUID userId, String idempotencyKey);

    Optional<PaymentOrder> findFirstByBookingIdAndProviderAndPaymentStatusInOrderByCreatedAtDesc(
            UUID bookingId,
            PaymentGatewayProvider provider,
            List<PaymentOrderStatus> statuses);

    Optional<PaymentOrder> findFirstByBookingIdAndPaymentStatusOrderByCreatedAtDesc(
            UUID bookingId,
            PaymentOrderStatus status);

    List<PaymentOrder> findByProviderAndPaymentStatusInAndCreatedAtBefore(
            PaymentGatewayProvider provider,
            List<PaymentOrderStatus> statuses,
            LocalDateTime cutoff);

    Page<PaymentOrder> findAllByOrderByCreatedAtDesc(Pageable pageable);

    Page<PaymentOrder> findByUserIdOrderByCreatedAtDesc(UUID userId, Pageable pageable);
}
