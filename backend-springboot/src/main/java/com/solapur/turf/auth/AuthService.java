package com.solapur.turf.auth;

import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.common.ValidationUtil;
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
import io.jsonwebtoken.Claims;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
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
import java.util.Base64;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.scheduling.annotation.Scheduled;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    private static final int MAX_OTP_ATTEMPTS = 5;
    private static final long OTP_EXPIRY_MINUTES = 10;
    private static final String PURPOSE_PASSWORD_RESET = "PASSWORD_RESET";
    private static final String PURPOSE_AUTH_OTP = "AUTH_OTP";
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
    private final GoogleTokenVerifier googleTokenVerifier;

    @Value("${app.auth.dev-otp-preview:false}")
    private boolean devOtpPreview;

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
        otpCodeRepository.deleteByEmailAndPurpose(normalizedEmail, PURPOSE_PASSWORD_RESET);

        OtpCode otpCode = OtpCode.builder()
                .email(normalizedEmail)
                .code(hashOtp(normalizedEmail, otp))
                .expiry(timeProvider.nowDateTime().plusMinutes(OTP_EXPIRY_MINUTES))
                .attempts(0)
                .purpose(PURPOSE_PASSWORD_RESET)
                .targetChannel("EMAIL")
                .build();

        otpCodeRepository.save(otpCode);
        notificationService.sendOtpEmail(normalizedEmail, otp);
        log.info("Reset OTP generated and dispatched");
    }

    @Transactional(noRollbackFor = ApiException.class)
    public void resetPasswordWithOtp(ResetPasswordRequest request) {
        String normalizedEmail = request.getEmail().trim().toLowerCase();
        OtpCode latestOtp = otpCodeRepository.findActiveByEmailAndPurposeForUpdate(normalizedEmail, PURPOSE_PASSWORD_RESET)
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

    @Transactional
    public OtpRequestResponse requestAuthOtp(OtpAuthRequest request) {
        ResolvedIdentifier target = resolveAuthIdentifier(request.getIdentifier());
        String otp = String.format("%06d", SECURE_RANDOM.nextInt(1_000_000));

        otpCodeRepository.deleteByEmailAndPurpose(target.storageKey(), PURPOSE_AUTH_OTP);
        OtpCode otpCode = OtpCode.builder()
                .email(target.storageKey())
                .code(hashOtp(PURPOSE_AUTH_OTP + ":" + target.storageKey(), otp))
                .expiry(timeProvider.nowDateTime().plusMinutes(OTP_EXPIRY_MINUTES))
                .attempts(0)
                .purpose(PURPOSE_AUTH_OTP)
                .targetChannel(target.channel())
                .build();
        otpCodeRepository.save(otpCode);

        if ("EMAIL".equals(target.channel())) {
            notificationService.sendLoginOtpEmail(target.normalizedValue(), otp);
        } else {
            // In local dev without paid SMS gateway, also mirror OTP email to Mailpit if user already has an email
            userRepository.findByPhone(target.normalizedValue())
                    .map(User::getEmail)
                    .filter(email -> email != null && !email.isBlank())
                    .ifPresent(email -> notificationService.sendLoginOtpEmail(email, otp));
            log.info("Phone auth OTP generated for target={}", target.maskedTarget());
        }

        return OtpRequestResponse.builder()
                .channel(target.channel())
                .maskedTarget(target.maskedTarget())
                .expiresInSeconds(OTP_EXPIRY_MINUTES * 60)
                .resendCooldownSeconds(30)
                .message("Verification code sent to " + target.maskedTarget())
                .devOtpHint(devOtpPreview ? otp : null)
                .build();
    }

    @Transactional(noRollbackFor = ApiException.class)
    public AuthResponse verifyAuthOtp(OtpVerifyRequest request) {
        ResolvedIdentifier target = resolveAuthIdentifier(request.getIdentifier());
        OtpCode latestOtp = otpCodeRepository.findActiveByEmailAndPurposeForUpdate(target.storageKey(), PURPOSE_AUTH_OTP)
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

        String expectedHash = hashOtp(PURPOSE_AUTH_OTP + ":" + target.storageKey(), request.getOtp().trim());
        boolean matches = MessageDigest.isEqual(
                latestOtp.getCode().getBytes(StandardCharsets.UTF_8),
                expectedHash.getBytes(StandardCharsets.UTF_8));
        if (!matches) {
            int nextAttempts = latestOtp.getAttempts() + 1;
            latestOtp.setAttempts(nextAttempts);
            if (nextAttempts >= MAX_OTP_ATTEMPTS) {
                latestOtp.setUsed(true);
            }
            otpCodeRepository.save(latestOtp);
            throw new ApiException("Invalid or expired OTP", HttpStatus.BAD_REQUEST);
        }

        latestOtp.setUsed(true);
        otpCodeRepository.save(latestOtp);

        Optional<User> existingOpt = "EMAIL".equals(target.channel())
                ? userRepository.findByEmail(target.normalizedValue())
                : userRepository.findByPhone(target.normalizedValue());

        if (existingOpt.isPresent()) {
            User existing = existingOpt.get();
            assertLoginEligible(existing);
            return issueTokensForUser(existing, "Signed in with OTP");
        }

        Map<String, Object> claims = new HashMap<>();
        claims.put("authProvider", "OTP");
        claims.put("verifiedChannel", target.channel());
        claims.put("verifiedIdentifier", target.normalizedValue());
        if ("EMAIL".equals(target.channel())) {
            claims.put("prefilledEmail", target.normalizedValue());
        }
        String signupToken = jwtService.generateSignupCompletionToken(target.storageKey(), claims);

        return AuthResponse.builder()
                .needsProfileCompletion(true)
                .signupToken(signupToken)
                .verifiedChannel(target.channel())
                .verifiedIdentifier(target.normalizedValue())
                .prefilledEmail("EMAIL".equals(target.channel()) ? target.normalizedValue() : null)
                .message("OTP verified. Complete your player profile to continue.")
                .build();
    }

    @Transactional
    public AuthResponse authenticateWithGoogle(GoogleAuthRequest request) {
        VerifiedGoogleIdentity identity = googleTokenVerifier.verify(request.getIdToken());
        Optional<User> existingOpt = userRepository.findByGoogleSub(identity.getSubject())
                .or(() -> userRepository.findByEmail(identity.getEmail()));

        if (existingOpt.isPresent()) {
            User user = existingOpt.get();
            assertLoginEligible(user);
            boolean updated = false;
            if (user.getGoogleSub() == null || user.getGoogleSub().isBlank()) {
                user.setGoogleSub(identity.getSubject());
                updated = true;
            }
            if ((user.getAvatarUrl() == null || user.getAvatarUrl().isBlank())
                    && identity.getPictureUrl() != null && !identity.getPictureUrl().isBlank()) {
                user.setAvatarUrl(identity.getPictureUrl());
                updated = true;
            }
            if (updated) {
                user = userRepository.save(user);
            }
            return issueTokensForUser(user, "Signed in with Google");
        }

        Map<String, Object> claims = new HashMap<>();
        claims.put("authProvider", "GOOGLE");
        claims.put("verifiedChannel", "GOOGLE");
        claims.put("verifiedIdentifier", identity.getEmail());
        claims.put("prefilledEmail", identity.getEmail());
        claims.put("prefilledName", identity.getFullName());
        claims.put("googleSub", identity.getSubject());
        if (identity.getPictureUrl() != null) {
            claims.put("avatarUrl", identity.getPictureUrl());
        }
        String signupToken = jwtService.generateSignupCompletionToken("GOOGLE:" + identity.getSubject(), claims);

        return AuthResponse.builder()
                .needsProfileCompletion(true)
                .signupToken(signupToken)
                .verifiedChannel("GOOGLE")
                .verifiedIdentifier(identity.getEmail())
                .prefilledName(identity.getFullName())
                .prefilledEmail(identity.getEmail())
                .message("Google account verified. Add your mobile number to start booking.")
                .build();
    }

    @Transactional
    public AuthResponse completeSignup(CompleteSignupRequest request) {
        Claims claims;
        try {
            claims = jwtService.parseSignupCompletionToken(request.getSignupToken());
        } catch (Exception e) {
            throw new ApiException("Verification session expired. Please verify again.", HttpStatus.UNAUTHORIZED);
        }

        String authProvider = stringClaim(claims, "authProvider", "OTP");
        String verifiedChannel = stringClaim(claims, "verifiedChannel", "EMAIL");
        String verifiedIdentifier = stringClaim(claims, "verifiedIdentifier", "");
        String googleSub = stringClaim(claims, "googleSub", null);
        String avatarUrl = stringClaim(claims, "avatarUrl", null);

        String resolvedEmail;
        String resolvedPhone;
        if ("PHONE".equals(verifiedChannel)) {
            resolvedPhone = verifiedIdentifier;
            resolvedEmail = request.getEmail() != null ? request.getEmail().trim().toLowerCase() : "";
        } else {
            resolvedEmail = verifiedIdentifier.trim().toLowerCase();
            resolvedPhone = normalizeIndianPhone(request.getPhone());
        }

        if (!ValidationUtil.isValidEmail(resolvedEmail)) {
            throw new ApiException("Please enter a valid email address", HttpStatus.BAD_REQUEST);
        }
        if (!ValidationUtil.isValidPhone(resolvedPhone)) {
            throw new ApiException("Please enter a valid 10-digit mobile number", HttpStatus.BAD_REQUEST);
        }

        if (userRepository.existsByEmail(resolvedEmail)) {
            throw new ApiException("An account with this email already exists. Please sign in.", HttpStatus.CONFLICT);
        }
        if (userRepository.existsByPhone(resolvedPhone)) {
            throw new ApiException("An account with this mobile number already exists. Please sign in.", HttpStatus.CONFLICT);
        }
        if (googleSub != null && userRepository.findByGoogleSub(googleSub).isPresent()) {
            throw new ApiException("This Google account is already linked.", HttpStatus.CONFLICT);
        }

        byte[] randomSecret = new byte[32];
        SECURE_RANDOM.nextBytes(randomSecret);
        String unguessableSecret = Base64.getEncoder().encodeToString(randomSecret);

        User newUser = User.builder()
                .email(resolvedEmail)
                .phone(resolvedPhone)
                .passwordHash(passwordEncoder.encode(unguessableSecret))
                .fullName(request.getFullName().trim())
                .role(UserRole.USER)
                .isVerified(true)
                .isActive(true)
                .authProvider(authProvider)
                .googleSub(googleSub)
                .avatarUrl(avatarUrl)
                .build();

        User saved = userRepository.save(newUser);
        userWalletRepository.save(UserWallet.builder().user(saved).build());
        log.info("Completed {} player signup for userId={}", authProvider, saved.getId());
        return issueTokensForUser(saved, "Welcome to Solapur Turf!");
    }

    private void assertLoginEligible(User user) {
        if (user.getRole() == UserRole.OWNER && !user.isVerified()) {
            throw new ApiException(
                    "Your account is pending admin approval. Please wait for confirmation.",
                    HttpStatus.FORBIDDEN);
        }
        if (!user.isActive()) {
            throw new ApiException(
                    "Your account is currently inactive. Please contact support.",
                    HttpStatus.FORBIDDEN);
        }
    }

    private ResolvedIdentifier resolveAuthIdentifier(String rawIdentifier) {
        String trimmed = ValidationUtil.sanitizeInput(rawIdentifier == null ? "" : rawIdentifier.trim());
        if (trimmed.isEmpty()) {
            throw new ApiException("Email address or 10-digit mobile number is required", HttpStatus.BAD_REQUEST);
        }
        if (trimmed.contains("@")) {
            String normalized = trimmed.toLowerCase();
            if (!ValidationUtil.isValidEmail(normalized)) {
                throw new ApiException("Enter a valid email address", HttpStatus.BAD_REQUEST);
            }
            return new ResolvedIdentifier("EMAIL", normalized, "EMAIL:" + normalized, ValidationUtil.maskEmail(normalized));
        }

        String phone = normalizeIndianPhone(trimmed);
        if (!ValidationUtil.isValidPhone(phone)) {
            throw new ApiException("Enter a valid email address or 10-digit mobile number", HttpStatus.BAD_REQUEST);
        }
        String maskedPhone = "+91 ******" + phone.substring(6);
        return new ResolvedIdentifier("PHONE", phone, "PHONE:" + phone, maskedPhone);
    }

    private String normalizeIndianPhone(String raw) {
        if (raw == null) {
            return "";
        }
        String digits = raw.replaceAll("\\D", "");
        if (digits.length() == 12 && digits.startsWith("91")) {
            digits = digits.substring(2);
        } else if (digits.length() == 11 && digits.startsWith("0")) {
            digits = digits.substring(1);
        }
        return digits;
    }

    private String stringClaim(Claims claims, String key, String fallback) {
        Object val = claims.get(key);
        return val != null ? val.toString() : fallback;
    }

    private record ResolvedIdentifier(String channel, String normalizedValue, String storageKey, String maskedTarget) {}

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
                .authProvider(user.getAuthProvider())
                .avatarUrl(user.getAvatarUrl())
                .build();
    }
}
