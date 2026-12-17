package com.solapur.turf.refund;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.PageResponse;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/refunds")
@RequiredArgsConstructor
public class RefundController {

    private final RefundService refundService;

    @GetMapping("/my-refunds")
    public ResponseEntity<ApiResponse<PageResponse<RefundDto>>> getMyRefunds(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit,
            @RequestParam(required = false) String status) {
        PageResponse<RefundDto> refunds = refundService.getUserRefunds(
                userDetails.getUser().getId(), page, limit, status);
        return ResponseEntity.ok(ApiResponse.success(refunds, "Your refunds retrieved successfully"));
    }

    @GetMapping("/booking/{bookingId}")
    public ResponseEntity<ApiResponse<List<RefundDto>>> getRefundsByBooking(
            @PathVariable UUID bookingId,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        boolean isAdmin = userDetails.getAuthorities().stream()
                .anyMatch(a -> a.getAuthority().equals("ROLE_ADMIN"));
        List<RefundDto> refunds = refundService.getRefundsByBooking(
                bookingId, userDetails.getUser().getId(), isAdmin);
        return ResponseEntity.ok(ApiResponse.success(refunds, "Refunds for booking retrieved successfully"));
    }

    @PostMapping("/request")
    public ResponseEntity<ApiResponse<RefundDto>> requestRefund(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey,
            @Valid @RequestBody RefundRequest request) {
        RefundDto refund = refundService.requestRefund(userDetails.getUser().getId(), request, idempotencyKey);
        return ResponseEntity.ok(ApiResponse.success(refund, "Refund request submitted successfully"));
    }

    @PatchMapping("/{id}/process")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<RefundDto>> processRefund(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody ProcessRefundRequest request) {
        request.setProcessedBy(userDetails.getUser().getId().toString());
        RefundDto refund = refundService.processRefund(id, request);
        return ResponseEntity.ok(ApiResponse.success(refund, "Refund processed successfully"));
    }

    @PostMapping("/{id}/reconcile")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<RefundDto>> reconcileRefund(@PathVariable UUID id) {
        RefundDto refund = refundService.reconcileRefund(id);
        return ResponseEntity.ok(ApiResponse.success(refund, "Refund status reconciled with gateway"));
    }

    @PatchMapping("/{id}/cancel")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<RefundDto>> cancelRefund(
            @PathVariable UUID id,
            @Valid @RequestBody CancelRefundRequest request) {
        RefundDto refund = refundService.cancelRefund(id, request.getReason());
        return ResponseEntity.ok(ApiResponse.success(refund, "Refund cancelled successfully"));
    }

    @GetMapping("/admin/all")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<PageResponse<RefundDto>>> getAllRefunds(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "20") int limit,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime endDate) {
        PageResponse<RefundDto> refunds = refundService.getAllRefunds(page, limit, status, startDate, endDate);
        return ResponseEntity.ok(ApiResponse.success(refunds, "All refunds retrieved successfully"));
    }

    @GetMapping("/admin/stats")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<Object>> getRefundStats() {
        Object stats = refundService.getRefundStats();
        return ResponseEntity.ok(ApiResponse.success(stats, "Refund statistics retrieved successfully"));
    }

    public static class RefundRequest {
        @NotNull(message = "Booking ID is required")
        private UUID bookingId;
        @Size(max = 500, message = "Reason must be 500 characters or fewer")
        private String reason;
        @Size(max = 32, message = "Refund method must be 32 characters or fewer")
        private String refundMethod; // "ORIGINAL_PAYMENT", "WALLET"
        @DecimalMin(value = "0.01", message = "Requested amount must be positive")
        private BigDecimal requestedAmount;

        public UUID getBookingId() { return bookingId; }
        public void setBookingId(UUID bookingId) { this.bookingId = bookingId; }
        public String getReason() { return reason; }
        public void setReason(String reason) { this.reason = reason; }
        public String getRefundMethod() { return refundMethod; }
        public void setRefundMethod(String refundMethod) { this.refundMethod = refundMethod; }
        public BigDecimal getRequestedAmount() { return requestedAmount; }
        public void setRequestedAmount(BigDecimal requestedAmount) { this.requestedAmount = requestedAmount; }
    }

    public static class ProcessRefundRequest {
        @NotBlank(message = "Action is required (APPROVE or REJECT)")
        private String action; // "APPROVE", "REJECT"
        private String processedBy;
        @Size(max = 500, message = "Notes must be 500 characters or fewer")
        private String notes;
        @DecimalMin(value = "0.01", message = "Approved amount must be positive")
        private BigDecimal approvedAmount;

        public String getAction() { return action; }
        public void setAction(String action) { this.action = action; }
        public String getProcessedBy() { return processedBy; }
        public void setProcessedBy(String processedBy) { this.processedBy = processedBy; }
        public String getNotes() { return notes; }
        public void setNotes(String notes) { this.notes = notes; }
        public BigDecimal getApprovedAmount() { return approvedAmount; }
        public void setApprovedAmount(BigDecimal approvedAmount) { this.approvedAmount = approvedAmount; }
    }

    public static class CancelRefundRequest {
        @Size(max = 500, message = "Reason must be 500 characters or fewer")
        private String reason;

        public String getReason() { return reason; }
        public void setReason(String reason) { this.reason = reason; }
    }
}
