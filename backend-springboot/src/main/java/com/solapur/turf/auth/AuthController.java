package com.solapur.turf.auth;

import com.solapur.turf.common.ApiResponse;
import com.solapur.turf.common.TrustedIpResolver;
import com.solapur.turf.common.ValidationUtil;
import com.solapur.turf.user.UserDto;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;
    private final SecurityAuditService securityAuditService;
    private final TrustedIpResolver trustedIpResolver;

    @PostMapping("/register")
    public ResponseEntity<ApiResponse<AuthResponse>> register(
            @Valid @RequestBody RegisterRequest request) {

        String sanitizedEmail = ValidationUtil.sanitizeInput(request.getEmail());
        if (!ValidationUtil.isValidEmail(sanitizedEmail)) {
            throw new IllegalArgumentException("Invalid email format");
        }
        if (!ValidationUtil.isValidPhone(request.getPhone())) {
            throw new IllegalArgumentException("Invalid phone number format");
        }

        AuthResponse authResponse = authService.register(request);
        return ResponseEntity
                .status(HttpStatus.CREATED)
                .body(ApiResponse.created(authResponse, "Registration successful"));
    }

    @PostMapping(value = "/owner-documents", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<java.util.Map<String, Object>>> uploadPendingOwnerDocument(
            @RequestParam("email") String email,
            @RequestParam("password") String password,
            @RequestParam("documentType") String documentType,
            @RequestParam("file") MultipartFile file) {
        return ResponseEntity.ok(ApiResponse.success(
                authService.uploadPendingOwnerDocument(email, password, documentType, file),
                "Verification document uploaded successfully"));
    }

    @PostMapping("/login")
    public ResponseEntity<ApiResponse<AuthResponse>> login(
            @Valid @RequestBody LoginRequest request,
            HttpServletRequest httpRequest) {

        String clientIp = trustedIpResolver.resolveClientIp(httpRequest);
        String identifier = ValidationUtil.sanitizeInput(request.getIdentifier());

        if (securityAuditService.isAccountLocked(identifier, clientIp)) {
            return ResponseEntity
                    .status(HttpStatus.TOO_MANY_REQUESTS)
                    .body(ApiResponse.error("Account temporarily locked due to multiple failed attempts"));
        }

        try {
            AuthResponse authResponse = authService.login(request);
            securityAuditService.resetFailedLogins(identifier, clientIp);
            return ResponseEntity.ok(ApiResponse.success(authResponse, "Login successful"));
        } catch (Exception e) {
            securityAuditService.recordFailedLogin(identifier, clientIp);
            throw e;
        }
    }

    @PostMapping("/refresh")
    public ResponseEntity<ApiResponse<AuthResponse>> refresh(
            @Valid @RequestBody RefreshTokenRequest request) {
        AuthResponse authResponse = authService.refreshToken(request.getRefreshToken());
        return ResponseEntity.ok(ApiResponse.success(authResponse, "Token refreshed successfully"));
    }

    @PostMapping("/logout")
    public ResponseEntity<ApiResponse<Object>> logout(
            HttpServletRequest httpRequest,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        String authHeader = httpRequest.getHeader("Authorization");
        String token = (authHeader != null && authHeader.startsWith("Bearer ")) ? authHeader.substring(7) : null;
        authService.logout(token, userDetails != null ? userDetails.getUser().getId() : null);
        return ResponseEntity.ok(ApiResponse.success(null, "Logged out successfully"));
    }

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserDto>> getCurrentUser(
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        UserDto dto = authService.getCurrentUser(userDetails.getUser().getId());
        return ResponseEntity.ok(ApiResponse.success(dto, "User profile fetched successfully"));
    }

    @PostMapping("/change-password")
    public ResponseEntity<ApiResponse<Object>> changePassword(
            @AuthenticationPrincipal CustomUserDetails userDetails,
            @Valid @RequestBody ChangePasswordRequest request) {
        authService.changePassword(userDetails.getUser().getId(), request);
        return ResponseEntity.ok(ApiResponse.success(null, "Password changed successfully"));
    }

    @PostMapping("/forgot-password/request")
    public ResponseEntity<ApiResponse<Object>> requestForgotPassword(
            @Valid @RequestBody ForgotPasswordRequest request) {
        authService.sendForgotPasswordOtp(request.getEmail());
        return ResponseEntity.ok(ApiResponse.success(
                null, "If an account exists for that email, an OTP has been sent"));
    }

    @PostMapping("/forgot-password/reset")
    public ResponseEntity<ApiResponse<Object>> resetPasswordWithOtp(
            @Valid @RequestBody ResetPasswordRequest request) {
        authService.resetPasswordWithOtp(request);
        return ResponseEntity.ok(ApiResponse.success(null, "Password reset successfully"));
    }

    @PostMapping("/otp/request")
    public ResponseEntity<ApiResponse<OtpRequestResponse>> requestAuthOtp(
            @Valid @RequestBody OtpAuthRequest request) {
        OtpRequestResponse response = authService.requestAuthOtp(request);
        return ResponseEntity.ok(ApiResponse.success(response, response.getMessage()));
    }

    @PostMapping("/otp/verify")
    public ResponseEntity<ApiResponse<AuthResponse>> verifyAuthOtp(
            @Valid @RequestBody OtpVerifyRequest request,
            HttpServletRequest httpRequest) {
        String clientIp = trustedIpResolver.resolveClientIp(httpRequest);
        String identifier = ValidationUtil.sanitizeInput(request.getIdentifier());

        if (securityAuditService.isAccountLocked(identifier, clientIp)) {
            return ResponseEntity
                    .status(HttpStatus.TOO_MANY_REQUESTS)
                    .body(ApiResponse.error("Too many invalid attempts. Please try again later."));
        }

        try {
            AuthResponse authResponse = authService.verifyAuthOtp(request);
            securityAuditService.resetFailedLogins(identifier, clientIp);
            return ResponseEntity.ok(ApiResponse.success(authResponse, authResponse.getMessage()));
        } catch (Exception e) {
            securityAuditService.recordFailedLogin(identifier, clientIp);
            throw e;
        }
    }

    @PostMapping("/google")
    public ResponseEntity<ApiResponse<AuthResponse>> googleSignIn(
            @Valid @RequestBody GoogleAuthRequest request) {
        AuthResponse authResponse = authService.authenticateWithGoogle(request);
        return ResponseEntity.ok(ApiResponse.success(authResponse, authResponse.getMessage()));
    }

    @PostMapping("/complete-signup")
    public ResponseEntity<ApiResponse<AuthResponse>> completeSignup(
            @Valid @RequestBody CompleteSignupRequest request) {
        AuthResponse authResponse = authService.completeSignup(request);
        return ResponseEntity
                .status(HttpStatus.CREATED)
                .body(ApiResponse.created(authResponse, authResponse.getMessage()));
    }
}
