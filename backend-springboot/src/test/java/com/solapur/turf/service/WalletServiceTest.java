package com.solapur.turf.service;

import com.solapur.turf.dto.TopUpRequest;
import com.solapur.turf.entity.UserWallet;
import com.solapur.turf.exception.ApiException;
import com.solapur.turf.repository.UserWalletRepository;
import com.solapur.turf.repository.WalletTransactionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class WalletServiceTest {
    private final UserWalletRepository wallets = mock(UserWalletRepository.class);
    private final WalletTransactionRepository ledger = mock(WalletTransactionRepository.class);
    private final WalletService service = new WalletService(wallets, ledger);
    private final UUID userId = UUID.randomUUID();
    private final UserWallet wallet = UserWallet.builder().id(UUID.randomUUID())
            .balance(new BigDecimal("100")).build();

    @BeforeEach
    void setup() {
        when(wallets.findByUserIdForUpdate(userId)).thenReturn(Optional.of(wallet));
        when(wallets.findByUserId(userId)).thenReturn(Optional.of(wallet));
    }

    @Test
    void rejectsNegativeDebit() {
        assertThrows(ApiException.class, () -> service.debitFunds(userId, new BigDecimal("-1"), "test"));
        assertEquals(new BigDecimal("100"), wallet.getBalance());
        verify(ledger, never()).save(any());
    }

    @Test
    void rejectsInsufficientBalance() {
        assertThrows(ApiException.class, () -> service.debitFunds(userId, new BigDecimal("101"), "test"));
        verify(ledger, never()).save(any());
    }

    @Test
    void rejectsNegativeCredit() {
        TopUpRequest request = new TopUpRequest();
        request.setAmount(new BigDecimal("-1"));
        request.setTransactionReference("test");
        assertThrows(ApiException.class, () -> service.addFunds(userId, request));
        verify(ledger, never()).save(any());
    }

    @Test
    void duplicateCreditDoesNotChangeBalance() {
        TopUpRequest request = new TopUpRequest();
        request.setAmount(BigDecimal.TEN);
        request.setTransactionReference("duplicate");
        when(ledger.existsByWalletIdAndTransactionReference(wallet.getId(), "duplicate")).thenReturn(true);
        service.addFunds(userId, request);
        assertEquals(new BigDecimal("100"), wallet.getBalance());
        verify(ledger, never()).save(any());
    }
}
