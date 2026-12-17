package com.solapur.turf.auth;

import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.notification.NotificationService;
import com.solapur.turf.turf.OwnerService;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.VerificationStatus;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserDto;
import com.solapur.turf.user.UserRepository;
import com.solapur.turf.wallet.UserWallet;
import com.solapur.turf.wallet.UserWalletRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;
import org.springframework.scheduling.annotation.Scheduled;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    private static final int MAX_OTP_ATTEMPTS = 5;
    private static final SecureRandom SECURE_RANDOM = new SecureRandom();

    private final UserRepository userRepository;
    private final UserWalletRepository userWalletRepository;
    private final TurfOwnerRepository turfOwnerRepository;
    private final OtpCodeRepository otpCodeRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AuthenticationManager authenticationManager;
    private final UserDetailsService userDetailsService;
    private final TokenBlacklistService tokenBlacklistService;
    private final NotificationService notificationService;
    private final OwnerService ownerService;
    private final TimeProvider timeProvider;

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        if (request.getRole() != UserRole.USER && request.getRole() != UserRole.OWNER) {
            throw new ApiException("Self-registration is restricted to USER or OWNER roles", HttpStatus.FORBIDDEN);
        }

        String normalizedEmail = request.getEmail().trim().toLowerCase();
        String normalizedPhone = request.getPhone().trim();

        if (userRepository.existsByEmail(normalizedEmail)) {
            throw new ApiException("Email already registered", HttpStatus.CONFLICT);
        }
        if (userRepository.existsByPhone(normalizedPhone)) {
            throw new ApiException("Phone number already registered", HttpStatus.CONFLICT);
        }

        log.info("Registering new user with role: {}", request.getRole());

        if (request.getRole() == UserRole.OWNER) {
            validateOwnerFields(request);
        }

        boolean isVerified = request.getRole() == UserRole.USER;
        boolean isActive = request.getRole() == UserRole.USER;

        User user = User.builder()
                .email(normalizedEmail)
                .phone(normalizedPhone)
                .passwordHash(passwordEncoder.encode(request.getPassword()))
                .fullName(request.getFullName().trim())
                .role(request.getRole())
                .isVerified(isVerified)
                .isActive(isActive)
                .build();

        User savedUser = userRepository.save(user);
        userWalletRepository.save(UserWallet.builder().user(savedUser).build());

        if (request.getRole() == UserRole.OWNER) {
            TurfOwner turfOwner = TurfOwner.builder()
                    .user(savedUser)
                    .businessName(request.getBusinessName())
                    .contactNumber(request.getContactNumber())
                    .addressLine1(request.getAddressLine1())
                    .addressLine2(request.getAddressLine2())
                    .city("Solapur")
                    .state("Maharashtra")
                    .pinCode(isBlank(request.getPinCode()) ? "413001" : request.getPinCode())
                    .upiId(request.getUpiId())
                    .bankAccountNumber(request.getBankAccountNumber())
                    .ifscCode(request.getIfscCode())
                    .gstNumber(request.getGstNumber())
                    .panNumber(request.getPanNumber())
                    .verificationStatus(VerificationStatus.PENDING)
                    .isActive(false)
                    .build();
            turfOwnerRepository.save(turfOwner);

            return AuthResponse.builder()
                    .accessToken(null)
                    .refreshToken(null)
                    .tokenType("Bearer")
                    .expiresIn(null)
                    .user(mapToUserDto(savedUser))
                    .message("Registration successful. Your account is pending admin approval.")
                    .build();
        }

        return issueTokensForUser(savedUser, "Registration successful. Welcome!");
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String identifier = request.getIdentifier().trim();
        User user = userRepository.findByEmail(identifier.toLowerCase())
                .or(() -> userRepository.findByEmail(identifier))
                .orElseGet(() -> userRepository.findByPhone(identifier)
                        .orElseThrow(() -> new ApiException("Invalid credentials", HttpStatus.UNAUTHORIZED)));

        if (user.getRole() == UserRole.OWNER && !user.isVerified()) {
            throw new ApiException(
                    "Your account is pending admin approval. Please wait for confirmation.",
                    HttpStatus.FORBIDDEN);
        }

        if (!user.isActive()) {
            throw new ApiException("Your account is currently inactive. Please contact support.", HttpStatus.FORBIDDEN);
        }

        try {
            authenticationManager.authenticate(
                    new UsernamePasswordAuthenticationToken(user.getEmail(), request.getPassword()));
        } catch (AuthenticationException e) {
            log.warn("Authentication failed for userId={}", user.getId());
            throw new ApiException("Invalid credentials", HttpStatus.UNAUTHORIZED);
        }

        return issueTokensForUser(user, "Login successful");
    }

    @Transactional
    public AuthResponse refreshToken(String refreshToken) {
        String username;
        try {
            if (!jwtService.isRefreshToken(refreshToken)) {
                throw new ApiException("Invalid token type; refresh token required", HttpStatus.UNAUTHORIZED);
            }
            username = jwtService.extractUsername(refreshToken);
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException("Invalid or malformed refresh token", HttpStatus.UNAUTHORIZED);
        }

        if (tokenBlacklistService.isBlacklisted(refreshToken)) {
            throw new ApiException("Refresh token has been invalidated", HttpStatus.UNAUTHORIZED);
        }

        CustomUserDetails userDetails = (CustomUserDetails) userDetailsService.loadUserByUsername(username);
        if (!userDetails.isEnabled() || !jwtService.isTokenValid(refreshToken, userDetails)) {
            throw new ApiException("Refresh token is expired or invalid", HttpStatus.UNAUTHORIZED);
        }

        String tokenHash = TokenBlacklistService.sha256Hex(refreshToken);
        LocalDateTime now = timeProvider.nowDateTime();
        RefreshToken stored = refreshTokenRepository.findByTokenHashForUpdate(tokenHash)
                .orElseThrow(() -> new ApiException("Refresh token session not found or revoked", HttpStatus.UNAUTHORIZED));

        if (stored.isRevoked()) {
            // Replay detected on a rotated/revoked refresh token -> revoke all user sessions
            refreshTokenRepository.revokeAllActiveByUserId(userDetails.getUser().getId(), now);
            log.warn("Refresh token reuse detected for userId={}; revoked all active sessions",
                    userDetails.getUser().getId());
            throw new ApiException("Refresh token has already been rotated or revoked", HttpStatus.UNAUTHORIZED);
        }
        if (now.isAfter(stored.getExpiresAt())) {
            stored.setRevoked(true);
            stored.setRevokedAt(now);
            refreshTokenRepository.save(stored);
            throw new ApiException("Refresh token is expired", HttpStatus.UNAUTHORIZED);
        }

        String newAccessToken = jwtService.generateToken(userDetails);
        String newRefreshToken = jwtService.generateRefreshToken(userDetails);
        String newTokenId = jwtService.extractTokenId(newRefreshToken);

        stored.setRevoked(true);
        stored.setRevokedAt(now);
        stored.setReplacedByTokenId(newTokenId);
        refreshTokenRepository.save(stored);

        persistRefreshToken(userDetails.getUser(), newRefreshToken);
        tokenBlacklistService.blacklist(refreshToken, jwtService.extractExpirationMillis(refreshToken));

        return AuthResponse.builder()
                .accessToken(newAccessToken)
                .refreshToken(newRefreshToken)
                .tokenType("Bearer")
                .expiresIn(jwtService.getAccessTokenExpirationMs() / 1000)
                .user(mapToUserDto(userDetails.getUser()))
                .message("Token refreshed successfully")
                .build();
    }

    @Transactional
    public void logout(String accessToken, UUID userId) {
        if (accessToken != null && !accessToken.isBlank()) {
            try {
                long expiry = jwtService.extractExpirationMillis(accessToken);
                tokenBlacklistService.blacklist(accessToken, expiry);
            } catch (Exception ignored) {
            }
        }
        if (userId != null) {
            refreshTokenRepository.revokeAllActiveByUserId(userId, timeProvider.nowDateTime());
        }
    }

    public UserDto getCurrentUser(UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
        return mapToUserDto(user);
    }

    @Transactional
    public void changePassword(UUID userId, ChangePasswordRequest request) {
        if (!request.getNewPassword().equals(request.getConfirmPassword())) {
            throw new ApiException("New password and confirmation do not match", HttpStatus.BAD_REQUEST);
        }

        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        if (!passwordEncoder.matches(request.getCurrentPassword(), user.getPasswordHash())) {
            throw new ApiException("Current password is incorrect", HttpStatus.UNAUTHORIZED);
        }

        user.setPasswordHash(passwordEncoder.encode(request.getNewPassword()));
        userRepository.save(user);
        refreshTokenRepository.revokeAllActiveByUserId(userId, timeProvider.nowDateTime());
    }

    @Transactional
    public void sendForgotPasswordOtp(String email) {
        String normalizedEmail = email.trim().toLowerCase();
        Optional<User> userOpt = userRepository.findByEmail(normalizedEmail);
        if (userOpt.isEmpty()) {
            log.info("Password reset requested for unregistered email (generic 200 returned)");
            return;
        }

        String otp = String.format("%06d", SECURE_RANDOM.nextInt(1_000_000));
        otpCodeRepository.deleteByEmail(normalizedEmail);

        OtpCode otpCode = OtpCode.builder()
                .email(normalizedEmail)
                .code(hashOtp(normalizedEmail, otp))
                .expiry(timeProvider.nowDateTime().plusMinutes(10))
                .attempts(0)
                .build();

        otpCodeRepository.save(otpCode);
        notificationService.sendOtpEmail(normalizedEmail, otp);
        log.info("Reset OTP generated and dispatched");
    }

    @Transactional(noRollbackFor = ApiException.class)
    public void resetPasswordWithOtp(ResetPasswordRequest request) {
        String normalizedEmail = request.getEmail().trim().toLowerCase();
        OtpCode latestOtp = otpCodeRepository.findActiveByEmailForUpdate(normalizedEmail)
                .stream()
                .findFirst()
                .orElseThrow(() -> new ApiException("Invalid or expired OTP", HttpStatus.BAD_REQUEST));

        if (latestOtp.isExpired(timeProvider.nowDateTime())) {
            latestOtp.setUsed(true);
            otpCodeRepository.save(latestOtp);
            throw new ApiException("OTP has expired. Please request a new one.", HttpStatus.BAD_REQUEST);
        }

        if (latestOtp.getAttempts() >= MAX_OTP_ATTEMPTS) {
            latestOtp.setUsed(true);
            otpCodeRepository.save(latestOtp);
            throw new ApiException("Too many invalid OTP attempts. Please request a new OTP.", HttpStatus.TOO_MANY_REQUESTS);
        }

        String expectedHash = hashOtp(normalizedEmail, request.getOtp().trim());
        boolean otpMatches = MessageDigest.isEqual(
                latestOtp.getCode().getBytes(StandardCharsets.UTF_8),
                expectedHash.getBytes(StandardCharsets.UTF_8));
        if (!otpMatches) {
            int nextAttempts = latestOtp.getAttempts() + 1;
            latestOtp.setAttempts(nextAttempts);
            if (nextAttempts >= MAX_OTP_ATTEMPTS) {
                latestOtp.setUsed(true);
            }
            otpCodeRepository.save(latestOtp);
            throw new ApiException("Invalid or expired OTP", HttpStatus.BAD_REQUEST);
        }

        User user = userRepository.findByEmail(normalizedEmail)
                .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));

        user.setPasswordHash(passwordEncoder.encode(request.getNewPassword()));
        userRepository.save(user);

        latestOtp.setUsed(true);
        otpCodeRepository.save(latestOtp);
        refreshTokenRepository.revokeAllActiveByUserId(user.getId(), timeProvider.nowDateTime());

        log.info("Password reset successful for userId={}", user.getId());
    }

    @Scheduled(fixedRate = 3_600_000)
    @Transactional
    public void cleanupExpiredTokensAndOtps() {
        LocalDateTime now = timeProvider.nowDateTime();
        int deletedRefresh = refreshTokenRepository.deleteExpiredBefore(now);
        int deletedOtps = otpCodeRepository.deleteExpiredBefore(now);
        if (deletedRefresh > 0 || deletedOtps > 0) {
            log.info("Cleaned up {} expired refresh tokens and {} expired OTPs", deletedRefresh, deletedOtps);
        }
    }

    private String hashOtp(String normalizedEmail, String rawOtp) {
        return TokenBlacklistService.sha256Hex(normalizedEmail + ":" + rawOtp);
    }

    private AuthResponse issueTokensForUser(User user, String message) {
        CustomUserDetails userDetails = new CustomUserDetails(user);
        String accessToken = jwtService.generateToken(userDetails);
        String refreshToken = jwtService.generateRefreshToken(userDetails);
        persistRefreshToken(user, refreshToken);

        return AuthResponse.builder()
                .accessToken(accessToken)
                .refreshToken(refreshToken)
                .tokenType("Bearer")
                .expiresIn(jwtService.getAccessTokenExpirationMs() / 1000)
                .user(mapToUserDto(user))
                .message(message)
                .build();
    }

    private void persistRefreshToken(User user, String refreshToken) {
        String tokenId = jwtService.extractTokenId(refreshToken);
        if (tokenId == null || tokenId.isBlank()) {
            tokenId = UUID.randomUUID().toString();
        }
        LocalDateTime expiresAt = timeProvider.nowDateTime()
                .plusNanos(jwtService.getRefreshTokenExpirationMs() * 1_000_000L);
        refreshTokenRepository.save(RefreshToken.builder()
                .user(user)
                .tokenId(tokenId)
                .tokenHash(TokenBlacklistService.sha256Hex(refreshToken))
                .expiresAt(expiresAt)
                .revoked(false)
                .build());
    }

    @Transactional
    public java.util.Map<String, Object> uploadPendingOwnerDocument(
            String email, String password, String documentType, MultipartFile file) {
        String normalizedEmail = email != null ? email.trim().toLowerCase() : "";
        User user = userRepository.findByEmail(normalizedEmail)
                .orElseThrow(() -> new ApiException("Invalid credentials", HttpStatus.UNAUTHORIZED));

        if (!passwordEncoder.matches(password != null ? password : "", user.getPasswordHash())) {
            throw new ApiException("Invalid credentials", HttpStatus.UNAUTHORIZED);
        }
        if (user.getRole() != UserRole.OWNER) {
            throw new ApiException("Only owner accounts can upload KYC documents", HttpStatus.FORBIDDEN);
        }
        TurfOwner owner = turfOwnerRepository.findByUserId(user.getId())
                .orElseThrow(() -> new ApiException("Owner profile not found", HttpStatus.NOT_FOUND));
        if (owner.getVerificationStatus() != VerificationStatus.PENDING) {
            throw new ApiException(
                    "Approved or rejected owner accounts must authenticate normally to manage documents",
                    HttpStatus.FORBIDDEN);
        }

        return ownerService.uploadVerificationDocument(user, file, documentType);
    }

    private void validateOwnerFields(RegisterRequest req) {
        if (isBlank(req.getBusinessName())) throw new ApiException("Business name is required", HttpStatus.BAD_REQUEST);
        if (isBlank(req.getContactNumber())) throw new ApiException("Business contact number is required", HttpStatus.BAD_REQUEST);
        if (isBlank(req.getAddressLine1())) throw new ApiException("Turf address is required", HttpStatus.BAD_REQUEST);
        if (isBlank(req.getUpiId())) throw new ApiException("UPI ID is required for settlements", HttpStatus.BAD_REQUEST);
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }

    public UserDto mapToUserDto(User user) {
        BigDecimal balance = userWalletRepository.findByUserId(user.getId())
                .map(UserWallet::getBalance)
                .orElse(BigDecimal.ZERO);

        return UserDto.builder()
                .userId(user.getId().toString())
                .email(user.getEmail())
                .phone(user.getPhone())
                .fullName(user.getFullName())
                .role(user.getRole())
                .isActive(user.isActive())
                .walletBalance(balance)
                .loyaltyPoints(user.getLoyaltyPoints() != null ? user.getLoyaltyPoints() : 0)
                .build();
    }
}
