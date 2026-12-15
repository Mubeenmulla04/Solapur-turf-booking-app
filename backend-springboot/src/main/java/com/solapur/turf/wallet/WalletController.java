package com.solapur.turf.wallet;
import com.solapur.turf.auth.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/wallets")
@RequiredArgsConstructor
public class WalletController {

    private final WalletService walletService;

    @GetMapping("/me")
    public ResponseEntity<UserWalletDto> getMyWallet(@AuthenticationPrincipal CustomUserDetails userDetails) {
        return ResponseEntity.ok(walletService.getWalletByUserId(userDetails.getUser().getId()));
    }

    @org.springframework.web.bind.annotation.PostMapping("/topup")
    public ResponseEntity<UserWalletDto> topUp(@AuthenticationPrincipal CustomUserDetails userDetails,
                                               @jakarta.validation.Valid @org.springframework.web.bind.annotation.RequestBody com.solapur.turf.wallet.TopUpRequest request) {
        throw new com.solapur.turf.common.ApiException("Wallet credits require verified gateway payment", org.springframework.http.HttpStatus.FORBIDDEN);
    }

    @GetMapping("/transactions")
    public ResponseEntity<com.solapur.turf.common.ApiResponse<com.solapur.turf.common.PageResponse<com.solapur.turf.wallet.WalletTransactionDto>>> getTransactions(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @org.springframework.web.bind.annotation.RequestParam(defaultValue = "1") int page,
            @org.springframework.web.bind.annotation.RequestParam(defaultValue = "10") int limit) {
        com.solapur.turf.common.PageResponse<com.solapur.turf.wallet.WalletTransactionDto> transactions = walletService.getTransactions(
                userDetails.getUser().getId(), page, limit);
        return ResponseEntity.ok(com.solapur.turf.common.ApiResponse.success(transactions, "Transactions fetched successfully"));
    }
}
