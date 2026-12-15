package com.solapur.turf.integration;

import com.solapur.turf.auth.OtpCode;
import com.solapur.turf.auth.OtpCodeRepository;
import com.solapur.turf.auth.RefreshTokenRepository;
import com.solapur.turf.auth.RevokedAccessTokenRepository;
import com.solapur.turf.auth.TokenBlacklistService;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MvcResult;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class AuthAndSecurityPgTest extends AbstractPostgresIntegrationTest {

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private RefreshTokenRepository refreshTokenRepository;

    @Autowired
    private RevokedAccessTokenRepository revokedAccessTokenRepository;

    @Autowired
    private TokenBlacklistService tokenBlacklistService;

    @Autowired
    private OtpCodeRepository otpCodeRepository;

    @Value("${jwt.secret}")
    private String jwtSecret;

    @Test
    void customerRegisterLoginRefreshRotationLogoutAndRoleGuards() throws Exception {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        String email = "cust_" + suffix + "@test.local";
        String phone = "98" + Math.abs(suffix.hashCode() % 100000000);
        if (phone.length() < 10) {
            phone = String.format("98%08d", Math.abs(suffix.hashCode() % 100000000));
        }

        // 1. Register customer
        String regBody = objectMapper.writeValueAsString(Map.of(
                "email", email,
                "phone", phone,
                "password", "StrongPass@123",
                "fullName", "Test Customer " + suffix,
                "role", "USER"
        ));

        MvcResult regRes = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(regBody))
                .andExpect(status().isCreated())
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(header().string("X-Frame-Options", "DENY"))
                .andReturn();

        var regJson = objectMapper.readTree(regRes.getResponse().getContentAsString()).get("data");
        String accessToken = regJson.get("accessToken").asText();
        String refreshToken = regJson.get("refreshToken").asText();
        assertFalse(accessToken.isBlank());
        assertFalse(refreshToken.isBlank());

        // 2. Role authorization: USER blocked from admin endpoint (403) & unauthenticated rejected (401)
        mockMvc.perform(get("/api/admin/dashboard/stats"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/admin/dashboard/stats")
                        .header("Authorization", "Bearer " + accessToken))
                .andExpect(status().isForbidden());

        // 3. Test seeding endpoint is disabled/denied when app.test-endpoints.enabled=false
        mockMvc.perform(post("/api/test/seed-turfs")
                        .header("Authorization", "Bearer " + accessToken))
                .andExpect(status().isForbidden());

        // 4. Refresh token cannot be used as Bearer access token
        mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + refreshToken))
                .andExpect(status().isUnauthorized());

        // 5. Refresh rotation issues new pair and revokes previous refresh token
        MvcResult refRes = mockMvc.perform(post("/api/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", refreshToken))))
                .andExpect(status().isOk())
                .andReturn();

        var refJson = objectMapper.readTree(refRes.getResponse().getContentAsString()).get("data");
        String newAccess = refJson.get("accessToken").asText();
        String newRefresh = refJson.get("refreshToken").asText();
        assertNotEquals(accessToken, newAccess);
        assertNotEquals(refreshToken, newRefresh);

        // Reuse of rotated refresh token must fail AND revoke the replacement token family
        mockMvc.perform(post("/api/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("refreshToken", refreshToken))))
                .andExpect(status().isUnauthorized());

        // 6. Login & Logout persistence check in PostgreSQL
        MvcResult loginRes = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "password", "StrongPass@123"))))
                .andExpect(status().isOk())
                .andReturn();
        String loggedInAccess = objectMapper.readTree(loginRes.getResponse().getContentAsString())
                .get("data").get("accessToken").asText();

        mockMvc.perform(post("/api/auth/logout")
                        .header("Authorization", "Bearer " + loggedInAccess))
                .andExpect(status().isOk());

        // Revoked access token rejected & persisted in revoked_access_tokens table
        mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + loggedInAccess))
                .andExpect(status().isUnauthorized());
        assertTrue(tokenBlacklistService.isBlacklisted(loggedInAccess));
        assertTrue(revokedAccessTokenRepository.count() >= 1);

        // Simulate backend restart: clear in-memory blacklist cache and confirm DB revocation still blocks it
        @SuppressWarnings("unchecked")
        Map<String, Long> memoryCache = (Map<String, Long>) ReflectionTestUtils.getField(tokenBlacklistService, "memoryCache");
        assertNotNull(memoryCache);
        memoryCache.clear();
        mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + loggedInAccess))
                .andExpect(status().isUnauthorized());

        // Expired & tampered JWT tokens rejected with 401
        String expiredJwt = Jwts.builder()
                .subject(email)
                .id(UUID.randomUUID().toString())
                .claim("tokenType", "access")
                .issuedAt(Date.from(Instant.now().minusSeconds(3600)))
                .expiration(Date.from(Instant.now().minusSeconds(60)))
                .signWith(Keys.hmacShaKeyFor(jwtSecret.getBytes(StandardCharsets.UTF_8)))
                .compact();
        mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + expiredJwt))
                .andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + loggedInAccess + "tampered"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void invalidLoginAndOtpAttemptLimitEnforcement() throws Exception {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        String email = "otp_" + suffix + "@test.local";
        User user = userRepository.save(User.builder()
                .email(email)
                .phone("97" + String.format("%08d", Math.abs(suffix.hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode("InitPass@123"))
                .fullName("OTP User")
                .role(UserRole.USER)
                .isActive(true)
                .build());

        // Wrong password returns 401
        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "password", "WrongPass@123"))))
                .andExpect(status().isUnauthorized());

        // Request OTP
        mockMvc.perform(post("/api/auth/forgot-password/request")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("email", email))))
                .andExpect(status().isOk());

        OtpCode otp = otpCodeRepository.findTopByEmailAndIsUsedFalseOrderByCreatedAtDesc(email).orElseThrow();
        assertEquals(6, otp.getCode().length());

        // Submit 5 invalid OTPs -> attempt limit locks out OTP even if valid code submitted afterwards
        for (int i = 0; i < 5; i++) {
            mockMvc.perform(post("/api/auth/forgot-password/reset")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "email", email,
                                    "otp", "000000",
                                    "newPassword", "NewPass@123"))))
                    .andExpect(status().is4xxClientError());
        }

        // Now even the real OTP must fail because max attempts exceeded / invalidated
        mockMvc.perform(post("/api/auth/forgot-password/reset")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "email", email,
                                "otp", otp.getCode(),
                                "newPassword", "NewPass@123"))))
                .andExpect(status().is4xxClientError());
        assertNotNull(user.getId());
    }
}
