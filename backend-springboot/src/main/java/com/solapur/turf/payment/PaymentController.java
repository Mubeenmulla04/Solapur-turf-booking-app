package com.solapur.turf.payment;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/payments")
@RequiredArgsConstructor
public class PaymentController {

    private final PaymentService paymentService;

    @PostMapping("/create-order")
    public ResponseEntity<ApiResponse<PaymentOrderResponse>> createOrder(
            @Valid @RequestBody PaymentOrderRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        PaymentOrderResponse order = paymentService.createOrder(request, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(order, "Payment order created successfully"));
    }

    @PostMapping("/verify")
    public ResponseEntity<ApiResponse<Map<String, Boolean>>> verifyPayment(
            @Valid @RequestBody PaymentVerificationRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isValid = paymentService.verifySignature(request, userDetails.getUser().getId());
        if (!isValid) {
            throw new ApiException("Invalid payment signature", HttpStatus.BAD_REQUEST);
        }
        return ResponseEntity.ok(ApiResponse.success(
                Collections.singletonMap("success", true),
                "Payment verified successfully"));
    }

    @PostMapping("/failure")
    public ResponseEntity<ApiResponse<Map<String, String>>> handleFailure(
            @Valid @RequestBody PaymentFailureRequest request,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        paymentService.handlePaymentFailure(request, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(
                Collections.singletonMap("status", "Handled"),
                "Payment failure recorded"));
    }

    @PostMapping("/bookings/{bookingId}/reconcile")
    public ResponseEntity<ApiResponse<PaymentReceiptDto>> reconcileBookingPayment(
            @PathVariable UUID bookingId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getUser().getRole() == UserRole.ADMIN;
        PaymentReceiptDto receipt = paymentService.reconcileBookingPayment(
                bookingId, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(receipt, "Payment reconciliation completed"));
    }

    @GetMapping("/bookings/{bookingId}/receipt")
    public ResponseEntity<ApiResponse<PaymentReceiptDto>> getBookingReceipt(
            @PathVariable UUID bookingId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getUser().getRole() == UserRole.ADMIN;
        PaymentReceiptDto receipt = paymentService.getBookingPaymentReceipt(
                bookingId, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(receipt, "Payment receipt retrieved"));
    }

    @GetMapping("/exceptions")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<List<PaymentException>>> getPaymentExceptions(
            @RequestParam(required = false) String status) {
        return ResponseEntity.ok(ApiResponse.success(
                paymentService.listPaymentExceptions(status), "Payment exceptions fetched"));
    }

    @PatchMapping("/exceptions/{id}/resolve")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<PaymentException>> resolvePaymentException(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody ResolvePaymentExceptionRequest request) {
        PaymentException resolved = paymentService.resolvePaymentException(
                id, request, userDetails.getUser().getId().toString());
        return ResponseEntity.ok(ApiResponse.success(resolved, "Payment exception resolved"));
    }

    @PostMapping("/webhook")
    public ResponseEntity<String> handleWebhook(
            @RequestBody String payload,
            @RequestHeader("X-Razorpay-Signature") String signature,
            @RequestHeader(value = "X-Razorpay-Event-Id", required = false) String eventId) {
        paymentService.handleWebhook(payload, signature, eventId);
        return ResponseEntity.ok("Received");
    }
}
