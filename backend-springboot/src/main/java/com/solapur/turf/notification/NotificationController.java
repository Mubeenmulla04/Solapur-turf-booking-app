package com.solapur.turf.notification;

import com.solapur.turf.auth.CustomUserDetails;
import com.solapur.turf.common.ApiResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/notifications")
@RequiredArgsConstructor
public class NotificationController {

    private final NotificationService notificationService;

    @GetMapping("/my")
    public ResponseEntity<ApiResponse<List<NotificationDto>>> getMyNotifications(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        List<NotificationDto> items = notificationService.getMyNotifications(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(items, "Notifications retrieved"));
    }

    @PatchMapping("/{id}/read")
    public ResponseEntity<ApiResponse<NotificationDto>> markAsRead(
            @PathVariable UUID id,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        NotificationDto dto = notificationService.markAsRead(userDetails.getUser().getId(), id);
        return ResponseEntity.ok(ApiResponse.success(dto, "Notification marked as read"));
    }

    @PatchMapping("/read-all")
    public ResponseEntity<ApiResponse<Map<String, Integer>>> markAllRead(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        int updated = notificationService.markAllRead(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(Map.of("updated", updated), "Notifications marked as read"));
    }
}
