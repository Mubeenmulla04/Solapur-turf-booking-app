package com.solapur.turf.payment;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface TransactionRepository extends JpaRepository<Transaction, UUID> {
    Optional<Transaction> findByGatewayOrderId(String gatewayOrderId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select t from Transaction t where t.gatewayOrderId = :orderId")
    Optional<Transaction> findByGatewayOrderIdForUpdate(@Param("orderId") String orderId);

    List<Transaction> findByUserIdOrderByCreatedAtDesc(UUID userId);

    List<Transaction> findByBookingIdOrderByCreatedAtDesc(UUID bookingId);

    Optional<Transaction> findFirstByBookingIdAndStatusAndTransactionTypeOrderByCreatedAtDesc(
            UUID bookingId,
            TransactionStatus status,
            TransactionType transactionType);

    Optional<Transaction> findFirstByBookingIdAndTransactionTypeOrderByCreatedAtDesc(
            UUID bookingId,
            TransactionType transactionType);

    Optional<Transaction> findByBookingId(UUID bookingId);

    Optional<Transaction> findByGatewayPaymentId(String gatewayPaymentId);

    Optional<Transaction> findByBookingIdAndStatusAndTransactionType(
            UUID bookingId,
            TransactionStatus status,
            TransactionType type);
}
