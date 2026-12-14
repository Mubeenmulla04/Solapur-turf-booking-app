package com.solapur.turf.repository;

import com.solapur.turf.entity.WalletTransaction;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.UUID;

@Repository
public interface WalletTransactionRepository extends JpaRepository<WalletTransaction, UUID> {
    boolean existsByWalletIdAndTransactionReference(UUID walletId, String transactionReference);
    Page<WalletTransaction> findByWalletId(UUID walletId, Pageable pageable);
}
