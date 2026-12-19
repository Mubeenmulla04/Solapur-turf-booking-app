package com.solapur.turf.payment;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/payments/cashfree")
@RequiredArgsConstructor
public class CashfreePaymentController {

    private final CashfreePaymentService cashfreePaymentService;

    @PostMapping("/create-order")
    public ResponseEntity<ApiResponse<CashfreeOrderResponse>> createOrder(
            @Valid @RequestBody CashfreeOrderRequest request,
            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        CashfreeOrderResponse order = cashfreePaymentService.createOrder(
                request, userDetails.getUser().getId(), idempotencyKey);
        return ResponseEntity.ok(ApiResponse.success(order, "Cashfree payment order created"));
    }

    @GetMapping("/{orderId}/status")
    public ResponseEntity<ApiResponse<PaymentVerificationResponse>> getOrderStatus(
            @PathVariable String orderId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getUser().getRole() != null
                && "ADMIN".equalsIgnoreCase(userDetails.getUser().getRole().name());
        PaymentVerificationResponse status = cashfreePaymentService.getOrderStatus(
                orderId, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(status, "Cashfree order status retrieved"));
    }

    @PostMapping("/verify")
    public ResponseEntity<ApiResponse<PaymentVerificationResponse>> verifyPayment(
            @Valid @RequestBody CashfreeVerificationRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getUser().getRole() != null
                && "ADMIN".equalsIgnoreCase(userDetails.getUser().getRole().name());
        PaymentVerificationResponse result = cashfreePaymentService.verifyPayment(
                request, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(result, result.getMessage()));
    }
}
