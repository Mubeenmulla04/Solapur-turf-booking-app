package com.solapur.turf.wallet;
import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.PageResponse;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.util.UUID;

@RestController
@RequestMapping("/api/wallets")
@RequiredArgsConstructor
public class WalletController {

    private final WalletService walletService;

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserWalletDto>> getMyWallet(@AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(ApiResponse.success(
                walletService.getWalletByUserId(userDetails.getUser().getId()),
                "Wallet fetched successfully"));
    }

    @PostMapping("/topup")
    public ResponseEntity<ApiResponse<UserWalletDto>> topUp(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestBody(required = false) java.util.Map<String, Object> body) {
        throw new ApiException(
                "Wallet credits require verified gateway payment via /api/payments/create-order (WALLET_TOPUP)",
                HttpStatus.FORBIDDEN);
    }

    @PostMapping("/withdraw")
    public ResponseEntity<ApiResponse<UserWalletDto>> withdraw(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey,
            @Valid @RequestBody WithdrawRequest request) {
        String txRef = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? "WDR-" + idempotencyKey.trim()
                : "WDR-" + UUID.randomUUID();
        String description = (request.getReason() != null && !request.getReason().isBlank())
                ? request.getReason().trim()
                : "Wallet withdrawal request";
        UserWalletDto updated = walletService.debitFunds(
                userDetails.getUser().getId(),
                request.getAmount(),
                description,
                txRef);
        return ResponseEntity.ok(ApiResponse.success(updated, "Wallet debit recorded successfully"));
    }

    @GetMapping("/transactions")
    public ResponseEntity<ApiResponse<PageResponse<WalletTransactionDto>>> getTransactions(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int limit) {
        PageResponse<WalletTransactionDto> transactions = walletService.getTransactions(
                userDetails.getUser().getId(), page, limit);
        return ResponseEntity.ok(ApiResponse.success(transactions, "Transactions fetched successfully"));
    }

    @Data
    public static class WithdrawRequest {
        @NotNull(message = "Withdrawal amount is required")
        @DecimalMin(value = "10.00", message = "Minimum withdrawal amount is ₹10")
        @DecimalMax(value = "50000.00", message = "Maximum withdrawal amount is ₹50,000")
        private BigDecimal amount;

        @Size(max = 255, message = "Reason must be 255 characters or fewer")
        private String reason;
    }
}
