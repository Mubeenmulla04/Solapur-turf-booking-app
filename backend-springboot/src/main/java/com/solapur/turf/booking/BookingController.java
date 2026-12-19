package com.solapur.turf.booking;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.PageResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/bookings")
@RequiredArgsConstructor
public class BookingController {

    private final BookingService bookingService;

    @PostMapping("/quote")
    public ResponseEntity<ApiResponse<BookingQuoteResponse>> quoteBooking(
            @Valid @RequestBody BookingQuoteRequest request) {
        BookingQuoteResponse quote = bookingService.quoteBooking(request);
        return ResponseEntity.ok(ApiResponse.success(quote, "Booking quote calculated"));
    }

    @PostMapping
    public ResponseEntity<ApiResponse<BookingDto>> createBooking(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey,
            @Valid @RequestBody CreateBookingRequest request) {
        BookingDto booking = bookingService.createBooking(userDetails.getUser().getId(), request, idempotencyKey);
        return ResponseEntity
                .status(HttpStatus.CREATED)
                .body(ApiResponse.created(booking, "Slot reserved for payment"));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<BookingDto>> getBooking(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        BookingDto dto = bookingService.getBookingById(id, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(dto, "Booking fetched successfully"));
    }

    @GetMapping("/my-bookings")
    public ResponseEntity<ApiResponse<PageResponse<BookingDto>>> getMyBookings(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int limit) {
        PageResponse<BookingDto> bookings =
                bookingService.getUserBookings(userDetails.getUser().getId(), page, limit);
        return ResponseEntity.ok(ApiResponse.success(bookings, "Bookings fetched successfully"));
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<PageResponse<BookingDto>>> getAllBookings(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int limit) {
        PageResponse<BookingDto> bookings = bookingService.getAllBookings(page, limit);
        return ResponseEntity.ok(ApiResponse.success(bookings, "All bookings fetched successfully"));
    }

    @GetMapping("/owner-bookings")
    @PreAuthorize("hasRole('OWNER')")
    public ResponseEntity<ApiResponse<PageResponse<BookingDto>>> getOwnerBookings(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "50") int limit) {
        PageResponse<BookingDto> bookings =
                bookingService.getOwnerBookings(userDetails.getUser().getId(), page, limit);
        return ResponseEntity.ok(ApiResponse.success(bookings, "Owner bookings fetched successfully"));
    }

    @GetMapping("/owner-stats")
    @PreAuthorize("hasRole('OWNER')")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getOwnerStats(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        Map<String, Object> stats = bookingService.getOwnerStats(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(stats, "Owner stats fetched successfully"));
    }

    @GetMapping("/owner-analytics")
    @PreAuthorize("hasRole('OWNER')")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getOwnerAnalytics(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        Map<String, Object> analytics = bookingService.getOwnerAnalytics(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(analytics, "Owner analytics fetched successfully"));
    }

    @PatchMapping("/{id}/confirm")
    @PreAuthorize("hasRole('OWNER')")
    public ResponseEntity<ApiResponse<BookingDto>> confirmBooking(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        BookingDto dto = bookingService.confirmBooking(id, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(dto, "Booking confirmed successfully"));
    }

    @PatchMapping("/{id}/complete")
    @PreAuthorize("hasRole('OWNER')")
    public ResponseEntity<ApiResponse<BookingDto>> completeBooking(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        BookingDto dto = bookingService.completeBooking(id, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(dto, "Booking marked as completed"));
    }

    @PatchMapping("/{id}/collect-payment")
    @PreAuthorize("hasRole('OWNER')")
    public ResponseEntity<ApiResponse<BookingDto>> collectPayment(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        BookingDto dto = bookingService.collectPayment(id, userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(dto, "Payment collected successfully"));
    }

    @PatchMapping("/{id}/cancel")
    public ResponseEntity<ApiResponse<BookingDto>> cancelBooking(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody BookingCancellationRequest request) {
        BookingDto updated = bookingService.cancelBooking(id, userDetails.getUser().getId(), request);
        return ResponseEntity.ok(ApiResponse.success(updated, "Booking cancelled successfully"));
    }

    @GetMapping("/{id}/cancellation-policy")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getCancellationPolicy(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        bookingService.getBookingById(id, userDetails.getUser().getId());
        Map<String, Object> policy = bookingService.getCancellationPolicy(id);
        return ResponseEntity.ok(ApiResponse.success(policy, "Cancellation policy retrieved"));
    }

    @PostMapping("/{id}/request-cancellation")
    public ResponseEntity<ApiResponse<Object>> requestCancellation(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody BookingCancellationRequest request) {
        bookingService.requestCancellation(id, userDetails.getUser().getId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Cancellation request submitted"));
    }

    @PatchMapping("/{id}/reschedule")
    public ResponseEntity<ApiResponse<BookingDto>> rescheduleBooking(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody BookingRescheduleRequest request) {
        request.setBookingId(id);
        BookingDto rescheduled = bookingService.rescheduleBooking(userDetails.getUser().getId(), request);
        return ResponseEntity.ok(ApiResponse.success(rescheduled, "Booking rescheduled successfully"));
    }
}
