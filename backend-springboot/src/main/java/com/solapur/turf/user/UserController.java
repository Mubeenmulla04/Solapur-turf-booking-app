package com.solapur.turf.user;
import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.auth.ChangePasswordRequest;
import com.solapur.turf.common.InvalidRequestException;
import com.solapur.turf.common.PageResponse;
import com.solapur.turf.auth.CustomUserDetails;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.Set;
import java.util.UUID;

@RestController
@RequestMapping("/api/users")
@RequiredArgsConstructor
public class UserController {

    private static final Set<String> ALLOWED_SORT_FIELDS = Set.of(
            "createdAt", "fullName", "email", "phone", "role", "isActive"
    );

    private final UserService userService;

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserDto>> getCurrentUser(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UserDto user = userService.getUserProfile(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(user, "User profile retrieved successfully"));
    }

    @PutMapping("/me")
    public ResponseEntity<ApiResponse<UserDto>> updateProfile(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody UpdateUserProfileRequest updateDto) {
        // Map UpdateUserProfileRequest → UserDto using the builder
        UserDto dto = UserDto.builder()
                .fullName(updateDto.getName())
                .email(updateDto.getEmail())
                .phone(updateDto.getPhone())
                .favoriteSports(updateDto.getFavoriteSports())
                .preferredTimeSlots(updateDto.getPreferredTimeSlots())
                .build();
        UserDto user = userService.updateUserProfile(userDetails.getUser().getId(), dto);
        return ResponseEntity.ok(ApiResponse.success(user, "User profile updated successfully"));
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<PageResponse<UserDto>>> getAllUsers(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(defaultValue = "createdAt,desc") String[] sort,
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String role) {

        String sortField = (sort != null && sort.length > 0 && sort[0] != null && !sort[0].isBlank())
                ? sort[0].trim()
                : "createdAt";
        if (!ALLOWED_SORT_FIELDS.contains(sortField)) {
            throw new InvalidRequestException("Invalid sort field: " + sortField);
        }
        Sort.Direction direction = (sort != null && sort.length > 1 && "asc".equalsIgnoreCase(sort[1]))
                ? Sort.Direction.ASC : Sort.Direction.DESC;
        int zeroBasedPage = Math.max(0, page - 1);
        int clampedSize = Math.min(Math.max(1, size), 100);
        Pageable pageable = PageRequest.of(zeroBasedPage, clampedSize, Sort.by(direction, sortField));

        Page<UserDto> users = userService.getAllUsers(pageable, search, role);
        return ResponseEntity.ok(ApiResponse.success(new PageResponse<>(users), "Users retrieved successfully"));
    }

    @GetMapping("/count")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<Long>> countUsers() {
        return ResponseEntity.ok(ApiResponse.success(userService.countUsers(), "User count retrieved successfully"));
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<UserDto>> getUserById(@PathVariable UUID id) {
        UserDto user = userService.getUserById(id);
        return ResponseEntity.ok(ApiResponse.success(user, "User retrieved successfully"));
    }

    @PatchMapping("/{id}/status")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<UserDto>> updateUserStatus(
            @PathVariable UUID id,
            @Valid @RequestBody UserStatusRequest body) {
        return ResponseEntity.ok(ApiResponse.success(
                userService.updateUserStatus(id, body.isActive()),
                body.isActive() ? "User activated successfully" : "User suspended successfully"));
    }

    @PatchMapping("/{id}/role")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<UserDto>> updateUserRole(
            @PathVariable UUID id,
            @Valid @RequestBody UserRoleRequest body) {
        UserDto user = userService.updateUserRole(id, body.getRole());
        return ResponseEntity.ok(ApiResponse.success(user, "User role updated successfully"));
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<ApiResponse<Object>> deleteUser(@PathVariable UUID id) {
        userService.deleteUser(id);
        return ResponseEntity.ok(ApiResponse.success(null, "User deleted successfully"));
    }

    @PostMapping("/me/change-password")
    public ResponseEntity<ApiResponse<String>> changePassword(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody ChangePasswordRequest request) {
        if (!request.getNewPassword().equals(request.getConfirmPassword())) {
            throw new InvalidRequestException("New password and confirmation do not match");
        }
        userService.changePassword(
                userDetails.getUser().getId(),
                request.getCurrentPassword(),
                request.getNewPassword());
        return ResponseEntity.ok(ApiResponse.success("OK", "Password changed successfully"));
    }

    @PatchMapping("/me/fcm-token")
    public ResponseEntity<ApiResponse<Object>> updateFcmToken(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody FcmTokenRequest body) {
        userService.updateFcmToken(userDetails.getUser().getId(), body.getFcmToken());
        return ResponseEntity.ok(ApiResponse.success(null, "FCM token updated successfully"));
    }

    // ── Inline request DTOs ──────────────────────────────────────────────────

    @Data
    public static class UserStatusRequest {
        private boolean active;
    }

    @Data
    public static class UserRoleRequest {
        @NotBlank(message = "Role is required")
        @Pattern(regexp = "^(USER|OWNER|ADMIN)$", message = "Role must be USER, OWNER, or ADMIN")
        private String role;
    }

    @Data
    public static class FcmTokenRequest {
        @NotBlank(message = "FCM token is required")
        private String fcmToken;
    }
}
