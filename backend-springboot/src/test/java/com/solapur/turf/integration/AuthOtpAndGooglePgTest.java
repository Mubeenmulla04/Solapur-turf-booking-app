package com.solapur.turf.integration;

import com.fasterxml.jackson.databind.JsonNode;
import com.solapur.turf.auth.AuthService;
import com.solapur.turf.auth.GoogleTokenVerifier;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.auth.VerifiedGoogleIdentity;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import com.solapur.turf.wallet.UserWalletRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MvcResult;

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class AuthOtpAndGooglePgTest extends AbstractPostgresIntegrationTest {

    @Autowired private AuthService authService;
    @Autowired private GoogleTokenVerifier realGoogleTokenVerifier;
    @Autowired private UserRepository userRepository;
    @Autowired private UserWalletRepository userWalletRepository;
    @Autowired private PasswordEncoder passwordEncoder;

    private String uniquePhone(String tag) {
        int num = Math.abs(tag.hashCode() % 100000000);
        return String.format("97%08d", num);
    }

    @Test
    void devOtpPreviewOffByDefaultAndOtpLoginWorksForExistingEmailAndMobile() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        String phone = uniquePhone("otp_exist_" + tag);
        User existing = userRepository.save(User.builder()
                .email("player_" + tag + "@solapur.test")
                .phone(phone)
                .passwordHash(passwordEncoder.encode("Secret@1234"))
                .fullName("Existing OTP Player")
                .role(UserRole.USER)
                .isVerified(true)
                .isActive(true)
                .build());

        // 1. In pgtest/prod default (devOtpPreview=false), devOtpHint must never leak in response
        MvcResult noHintRes = mockMvc.perform(post("/api/auth/otp/request")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("identifier", existing.getEmail()))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.channel").value("EMAIL"))
                .andReturn();
        JsonNode noHintData = objectMapper.readTree(noHintRes.getResponse().getContentAsString()).get("data");
        assertTrue(noHintData.get("devOtpHint") == null || noHintData.get("devOtpHint").isNull());

        ReflectionTestUtils.setField(authService, "devOtpPreview", true);
        try {
            // 2. Request & verify via mobile (+91 normalized to 10 digits)
            MvcResult reqRes = mockMvc.perform(post("/api/auth/otp/request")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("identifier", "+91 " + phone))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.channel").value("PHONE"))
                    .andReturn();
            String otp = objectMapper.readTree(reqRes.getResponse().getContentAsString())
                    .get("data").get("devOtpHint").asText();
            assertEquals(6, otp.length());

            MvcResult verifyRes = mockMvc.perform(post("/api/auth/otp/verify")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "identifier", phone,
                                    "otp", otp))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.needsProfileCompletion").value(false))
                    .andExpect(jsonPath("$.data.accessToken").isNotEmpty())
                    .andExpect(jsonPath("$.data.user.email").value(existing.getEmail()))
                    .andReturn();

            String jwt = objectMapper.readTree(verifyRes.getResponse().getContentAsString())
                    .get("data").get("accessToken").asText();

            mockMvc.perform(get("/api/auth/me")
                            .header("Authorization", "Bearer " + jwt))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.userId").value(existing.getId().toString()));
        } finally {
            ReflectionTestUtils.setField(authService, "devOtpPreview", false);
        }
    }

    @Test
    void newMobileOtpSignupFlowCreatesUserAndLocksOnFiveBadAttempts() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        String lockedPhone = uniquePhone("otp_lck_" + tag);
        String newPhone = uniquePhone("otp_new_" + tag);
        String newEmail = "new_" + tag + "@solapur.test";

        ReflectionTestUtils.setField(authService, "devOtpPreview", true);
        try {
            mockMvc.perform(post("/api/auth/otp/request")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("identifier", lockedPhone))))
                    .andExpect(status().isOk());

            // 5 invalid attempts trigger security lockout (429 Too Many Requests on 6th attempt)
            for (int i = 0; i < 5; i++) {
                mockMvc.perform(post("/api/auth/otp/verify")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(objectMapper.writeValueAsString(Map.of(
                                        "identifier", lockedPhone,
                                        "otp", "000000"))))
                        .andExpect(status().isBadRequest());
            }
            mockMvc.perform(post("/api/auth/otp/verify")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "identifier", lockedPhone,
                                    "otp", "000000"))))
                    .andExpect(status().isTooManyRequests());

            // Valid OTP flow on unblocked mobile number for brand-new player
            MvcResult reqRes2 = mockMvc.perform(post("/api/auth/otp/request")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("identifier", newPhone))))
                    .andExpect(status().isOk())
                    .andReturn();
            String freshOtp = objectMapper.readTree(reqRes2.getResponse().getContentAsString())
                    .get("data").get("devOtpHint").asText();

            MvcResult verifyRes = mockMvc.perform(post("/api/auth/otp/verify")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "identifier", newPhone,
                                    "otp", freshOtp))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.needsProfileCompletion").value(true))
                    .andExpect(jsonPath("$.data.verifiedChannel").value("PHONE"))
                    .andExpect(jsonPath("$.data.verifiedIdentifier").value(newPhone))
                    .andReturn();
            String signupToken = objectMapper.readTree(verifyRes.getResponse().getContentAsString())
                    .get("data").get("signupToken").asText();

            // Signup completion token must NOT be accepted as a Bearer API token
            mockMvc.perform(get("/api/auth/me")
                            .header("Authorization", "Bearer " + signupToken))
                    .andExpect(status().isUnauthorized());

            // Complete signup -> creates user & wallet + issues real JWT
            MvcResult completeRes = mockMvc.perform(post("/api/auth/complete-signup")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "signupToken", signupToken,
                                    "fullName", "Rohan Shinde",
                                    "email", newEmail))))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.data.needsProfileCompletion").value(false))
                    .andExpect(jsonPath("$.data.user.email").value(newEmail))
                    .andExpect(jsonPath("$.data.user.phone").value(newPhone))
                    .andReturn();

            UUID createdId = UUID.fromString(objectMapper.readTree(completeRes.getResponse().getContentAsString())
                    .get("data").get("user").get("userId").asText());
            assertTrue(userWalletRepository.findByUserId(createdId).isPresent());
        } finally {
            ReflectionTestUtils.setField(authService, "devOtpPreview", false);
        }
    }

    @Test
    void googleSignInSupportsNewSignupCompletionAndExistingLoginAndRejectsBadTokens() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        String googleEmail = "google_" + tag + "@solapur.test";
        String googleSub = "sub_" + tag;
        String phone = uniquePhone("goog_" + tag);

        GoogleTokenVerifier stubVerifier = token -> {
            if ("valid-new-user-token".equals(token)) {
                return VerifiedGoogleIdentity.builder()
                        .subject(googleSub)
                        .email(googleEmail)
                        .emailVerified(true)
                        .fullName("Priya Deshmukh")
                        .pictureUrl("https://example.test/avatar.png")
                        .build();
            }
            throw new ApiException("Invalid or expired Google sign-in token", HttpStatus.UNAUTHORIZED);
        };

        ReflectionTestUtils.setField(authService, "googleTokenVerifier", stubVerifier);
        try {
            // 1. Bad token fails cleanly with 401
            mockMvc.perform(post("/api/auth/google")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("idToken", "forged-token"))))
                    .andExpect(status().isUnauthorized());

            // 2. First Google sign-in requests mobile number completion
            MvcResult firstRes = mockMvc.perform(post("/api/auth/google")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("idToken", "valid-new-user-token"))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.needsProfileCompletion").value(true))
                    .andExpect(jsonPath("$.data.verifiedChannel").value("GOOGLE"))
                    .andExpect(jsonPath("$.data.prefilledName").value("Priya Deshmukh"))
                    .andExpect(jsonPath("$.data.prefilledEmail").value(googleEmail))
                    .andReturn();

            String signupToken = objectMapper.readTree(firstRes.getResponse().getContentAsString())
                    .get("data").get("signupToken").asText();

            mockMvc.perform(post("/api/auth/complete-signup")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "signupToken", signupToken,
                                    "fullName", "Priya Deshmukh",
                                    "phone", phone))))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.data.user.authProvider").value("GOOGLE"));

            // 3. Subsequent Google sign-in authenticates directly with no extra form
            mockMvc.perform(post("/api/auth/google")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("idToken", "valid-new-user-token"))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.needsProfileCompletion").value(false))
                    .andExpect(jsonPath("$.data.accessToken").isNotEmpty());
        } finally {
            ReflectionTestUtils.setField(authService, "googleTokenVerifier", realGoogleTokenVerifier);
        }
    }
}
