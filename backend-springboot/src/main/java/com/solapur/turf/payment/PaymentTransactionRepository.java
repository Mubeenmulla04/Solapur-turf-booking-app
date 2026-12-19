package com.solapur.turf.payment;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface PaymentTransactionRepository extends JpaRepository<PaymentTransaction, UUID> {

    Optional<PaymentTransaction> findByProviderPaymentId(String providerPaymentId);

    List<PaymentTransaction> findByPaymentOrderIdOrderByCreatedAtDesc(UUID paymentOrderId);

    Optional<PaymentTransaction> findFirstByPaymentOrderIdAndTransactionStatusOrderByCreatedAtDesc(
            UUID paymentOrderId,
            String transactionStatus);
}
