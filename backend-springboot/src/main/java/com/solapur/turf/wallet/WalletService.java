package com.solapur.turf.wallet;

import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.PageResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class WalletService {

    private final UserWalletRepository userWalletRepository;
    private final WalletTransactionRepository walletTransactionRepository;

    @Transactional(readOnly = true)
    public UserWalletDto getWalletByUserId(UUID userId) {
        UserWallet wallet = userWalletRepository.findByUserId(userId)
                .orElseThrow(() -> new ApiException("Wallet not found for user", HttpStatus.NOT_FOUND));
        return mapToDto(wallet);
    }

    @Transactional
    public UserWalletDto addFunds(UUID userId, TopUpRequest request) {
        UserWallet wallet = userWalletRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new ApiException("Wallet not found", HttpStatus.NOT_FOUND));

        if (request.getAmount() == null || request.getAmount().signum() <= 0
                || request.getTransactionReference() == null || request.getTransactionReference().isBlank()) {
            throw new ApiException("Invalid wallet credit", HttpStatus.BAD_REQUEST);
        }
        if (walletTransactionRepository.existsByWalletIdAndTransactionReference(
                wallet.getId(), request.getTransactionReference())) {
            return mapToDto(wallet);
        }

        wallet.setBalance(wallet.getBalance().add(request.getAmount()));
        wallet.setTotalAdded(wallet.getTotalAdded().add(request.getAmount()));
        userWalletRepository.save(wallet);

        walletTransactionRepository.save(WalletTransaction.builder()
                .wallet(wallet)
                .amount(request.getAmount())
                .type("CREDIT")
                .transactionType("CREDIT")
                .description("Wallet Top-up")
                .transactionReference(request.getTransactionReference())
                .build());

        return mapToDto(wallet);
    }

    @Transactional
    public UserWalletDto creditRefund(UUID userId, BigDecimal amount, String transactionReference, String description) {
        UserWallet wallet = userWalletRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new ApiException("Wallet not found; manual reconciliation required", HttpStatus.CONFLICT));

        if (amount == null || amount.signum() <= 0
                || transactionReference == null || transactionReference.isBlank()) {
            throw new ApiException("Invalid refund wallet credit", HttpStatus.BAD_REQUEST);
        }
        if (walletTransactionRepository.existsByWalletIdAndTransactionReference(wallet.getId(), transactionReference)) {
            return mapToDto(wallet);
        }

        wallet.setBalance(wallet.getBalance().add(amount));
        wallet.setTotalAdded(wallet.getTotalAdded().add(amount));
        userWalletRepository.save(wallet);

        walletTransactionRepository.save(WalletTransaction.builder()
                .wallet(wallet)
                .amount(amount)
                .type("CREDIT")
                .transactionType("CREDIT")
                .description(description != null ? description : "Booking refund")
                .transactionReference(transactionReference)
                .build());

        return mapToDto(wallet);
    }

    @Transactional
    public UserWalletDto debitFunds(UUID userId, BigDecimal amount, String description) {
        return debitFunds(userId, amount, description, "DEBIT-" + UUID.randomUUID());
    }

    @Transactional
    public UserWalletDto debitFunds(UUID userId, BigDecimal amount, String description, String transactionReference) {
        UserWallet wallet = userWalletRepository.findByUserIdForUpdate(userId)
                .orElseThrow(() -> new ApiException("Wallet not found", HttpStatus.NOT_FOUND));

        if (amount == null || amount.signum() <= 0) {
            throw new ApiException("Invalid wallet debit", HttpStatus.BAD_REQUEST);
        }
        if (transactionReference != null && !transactionReference.isBlank()
                && walletTransactionRepository.existsByWalletIdAndTransactionReference(wallet.getId(), transactionReference)) {
            return mapToDto(wallet);
        }
        if (wallet.getBalance().compareTo(amount) < 0) {
            throw new ApiException("Insufficient wallet balance", HttpStatus.BAD_REQUEST);
        }

        wallet.setBalance(wallet.getBalance().subtract(amount));
        wallet.setTotalSpent(wallet.getTotalSpent().add(amount));
        userWalletRepository.save(wallet);

        walletTransactionRepository.save(WalletTransaction.builder()
                .wallet(wallet)
                .amount(amount)
                .type("DEBIT")
                .transactionType("DEBIT")
                .description(description != null ? description : "Wallet debit")
                .transactionReference(transactionReference)
                .build());

        return mapToDto(wallet);
    }

    @Transactional(readOnly = true)
    public boolean verifyWalletLedgerIntegrity(UUID userId) {
        UserWallet wallet = userWalletRepository.findByUserId(userId)
                .orElseThrow(() -> new ApiException("Wallet not found", HttpStatus.NOT_FOUND));
        List<WalletTransaction> txs = walletTransactionRepository.findByWalletId(
                wallet.getId(), Pageable.unpaged()).getContent();
        BigDecimal net = BigDecimal.ZERO;
        for (WalletTransaction tx : txs) {
            if ("CREDIT".equalsIgnoreCase(tx.getType())) {
                net = net.add(tx.getAmount());
            } else if ("DEBIT".equalsIgnoreCase(tx.getType())) {
                net = net.subtract(tx.getAmount());
            }
        }
        return net.compareTo(wallet.getBalance()) == 0;
    }

    @Transactional(readOnly = true)
    public PageResponse<WalletTransactionDto> getTransactions(UUID userId, int page, int limit) {
        UserWallet wallet = userWalletRepository.findByUserId(userId)
                .orElseThrow(() -> new ApiException("Wallet not found", HttpStatus.NOT_FOUND));

        Pageable pageable = PageRequest.of(Math.max(0, page - 1), limit,
                Sort.by(Sort.Direction.DESC, "createdAt"));
        Page<WalletTransaction> txPage = walletTransactionRepository.findByWalletId(wallet.getId(), pageable);
        return new PageResponse<>(txPage.map(this::mapToTxDto));
    }

    private UserWalletDto mapToDto(UserWallet wallet) {
        return UserWalletDto.builder()
                .id(wallet.getId())
                .balance(wallet.getBalance())
                .totalAdded(wallet.getTotalAdded())
                .totalSpent(wallet.getTotalSpent())
                .build();
    }

    private WalletTransactionDto mapToTxDto(WalletTransaction tx) {
        return WalletTransactionDto.builder()
                .id(tx.getId().toString())
                .amount(tx.getAmount())
                .type(tx.getType())
                .description(tx.getDescription())
                .transactionReference(tx.getTransactionReference())
                .createdAt(tx.getCreatedAt())
                .build();
    }
}
