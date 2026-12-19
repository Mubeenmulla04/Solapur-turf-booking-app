package com.solapur.turf.payment;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.UUID;

@Repository
public interface PaymentExceptionRepository extends JpaRepository<PaymentException, UUID> {
    List<PaymentException> findByStatusOrderByCreatedAtDesc(String status);
    List<PaymentException> findAllByOrderByCreatedAtDesc();
    boolean existsByGatewayPaymentIdAndExceptionType(String gatewayPaymentId, String exceptionType);
}
