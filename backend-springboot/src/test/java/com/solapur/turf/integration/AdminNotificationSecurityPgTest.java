package com.solapur.turf.integration;

import com.solapur.turf.admin.DatabaseBackupService;
import com.solapur.turf.auth.UserRole;
import com.solapur.turf.common.ValidationUtil;
import com.solapur.turf.config.EnvironmentValidator;
import com.solapur.turf.notification.EmailService;
import com.solapur.turf.turf.SportType;
import com.solapur.turf.turf.SurfaceType;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.VerificationStatus;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import jakarta.mail.Multipart;
import jakarta.mail.Part;
import jakarta.mail.Session;
import jakarta.mail.internet.MimeMessage;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mock.env.MockEnvironment;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockMultipartHttpServletRequestBuilder;

import java.math.BigDecimal;
import java.time.LocalTime;
import java.util.Map;
import java.util.Properties;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class AdminNotificationSecurityPgTest extends AbstractPostgresIntegrationTest {

    @Autowired private UserRepository userRepository;
    @Autowired private TurfOwnerRepository turfOwnerRepository;
    @Autowired private TurfListingRepository turfListingRepository;
    @Autowired private PasswordEncoder passwordEncoder;

    private User createUser(String prefix, String tag, UserRole role) {
        int hash = Math.abs((prefix + tag).hashCode() % 100000000);
        String digits = String.format("%08d", hash);
        String lead = switch (role) {
            case ADMIN -> "99";
            case OWNER -> "98";
            default -> "97";
        };
        return userRepository.save(User.builder()
                .email(prefix + "_" + tag + "@test.local")
                .phone(lead + digits)
                .passwordHash(passwordEncoder.encode("StrongPass@123"))
                .fullName(prefix + " " + tag)
                .role(role)
                .isVerified(true)
                .isActive(true)
                .build());
    }

    private String loginJwt(String email) throws Exception {
        String simulatedIp = "10.1." + ((Math.abs(email.hashCode()) >> 8) & 0xFF)
                + "." + ((Math.abs(email.hashCode()) % 200) + 10);
        MvcResult res = mockMvc.perform(post("/api/auth/login")
                        .with(req -> {
                            req.setRemoteAddr(simulatedIp);
                            return req;
                        })
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "password", "StrongPass@123"))))
                .andExpect(status().isOk())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString())
                .get("data").get("accessToken").asText();
    }

    @Test
    void maintenanceModeValidationAuditDeduplicationAndInAppNotifications() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        User admin = createUser("adm", tag, UserRole.ADMIN);
        User user1 = createUser("usr1", tag, UserRole.USER);
        User ownerUser = createUser("own1", tag, UserRole.OWNER);

        String adminJwt = loginJwt(admin.getEmail());
        String userJwt = loginJwt(user1.getEmail());
        String ownerJwt = loginJwt(ownerUser.getEmail());

        // 1. PlatformSettings validation rejects invalid commission > 50% with 400
        mockMvc.perform(put("/api/admin/settings")
                        .header("Authorization", "Bearer " + adminJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "platformName", "Solapur Turf",
                                "commissionPercent", 95,
                                "partialAdvanceAmount", 0,
                                "minimumCancellationHours", 2,
                                "maximumAdvanceBookingDays", 30,
                                "maxBookingsPerUser", 5,
                                "supportEmail", "support@solapurturf.com",
                                "supportContact", "+91 9876543210",
                                "maintenanceMode", false))))
                .andExpect(status().isBadRequest());

        // 2. Enable maintenance mode -> public /turfs returns 503 while admin & auth & health stay open
        mockMvc.perform(put("/api/admin/settings")
                        .header("Authorization", "Bearer " + adminJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "platformName", "Solapur Turf",
                                "commissionPercent", 10,
                                "partialAdvanceAmount", 0,
                                "minimumCancellationHours", 2,
                                "maximumAdvanceBookingDays", 30,
                                "maxBookingsPerUser", 5,
                                "supportEmail", "support@solapurturf.com",
                                "supportContact", "+91 9876543210",
                                "maintenanceMode", true))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.maintenanceMode").value(true));

        try {
            mockMvc.perform(get("/api/turfs")
                            .header("Authorization", "Bearer " + userJwt))
                    .andExpect(status().isServiceUnavailable())
                    .andExpect(jsonPath("$.error").value("MAINTENANCE_MODE"));

            mockMvc.perform(get("/api/health")).andExpect(status().isOk());
            mockMvc.perform(get("/api/admin/stats")
                            .header("Authorization", "Bearer " + adminJwt))
                    .andExpect(status().isOk());
        } finally {
            // Always reset maintenanceMode back to false and default 3% commission so subsequent tests aren't affected
            mockMvc.perform(put("/api/admin/settings")
                            .header("Authorization", "Bearer " + adminJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "platformName", "Solapur Turf",
                                    "commissionPercent", 3,
                                    "partialAdvanceAmount", 0,
                                    "minimumCancellationHours", 2,
                                    "maximumAdvanceBookingDays", 30,
                                    "maxBookingsPerUser", 5,
                                    "supportEmail", "support@solapurturf.com",
                                    "supportContact", "+91 9876543210",
                                    "maintenanceMode", false))))
                    .andExpect(status().isOk());
        }

        // After disabling maintenance mode, /api/turfs returns 200 again
        mockMvc.perform(get("/api/turfs")).andExpect(status().isOk());

        // 3. Duplicate /api/admin/audit-log removed cleanly; canonical /recent returns actor
        mockMvc.perform(get("/api/admin/audit-logs/recent")
                        .header("Authorization", "Bearer " + adminJwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].actor").exists());

        // 4. Broadcast targeted at USERS persists in-app notification for user1 ONLY (not owner)
        String uniqueTitle = "Match Alert " + tag;
        mockMvc.perform(post("/api/admin/notifications/broadcast")
                        .header("Authorization", "Bearer " + adminJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "title", uniqueTitle,
                                "message", "Special local match update for all players today!",
                                "audience", "USERS"))))
                .andExpect(status().isOk());

        MvcResult userNotifs = mockMvc.perform(get("/api/notifications/my")
                        .header("Authorization", "Bearer " + userJwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].title").value(uniqueTitle))
                .andExpect(jsonPath("$.data[0].isRead").value(false))
                .andReturn();

        String notifId = objectMapper.readTree(userNotifs.getResponse().getContentAsString())
                .get("data").get(0).get("id").asText();

        // Owner did not receive USERS-only broadcast
        MvcResult ownerNotifs = mockMvc.perform(get("/api/notifications/my")
                        .header("Authorization", "Bearer " + ownerJwt))
                .andExpect(status().isOk())
                .andReturn();
        assertFalse(ownerNotifs.getResponse().getContentAsString().contains(uniqueTitle));

        // Cross-user mark read forbidden (403)
        mockMvc.perform(patch("/api/notifications/" + notifId + "/read")
                        .header("Authorization", "Bearer " + ownerJwt))
                .andExpect(status().isForbidden());

        // Owner of notification marks read cleanly (200)
        mockMvc.perform(patch("/api/notifications/" + notifId + "/read")
                        .header("Authorization", "Bearer " + userJwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.isRead").value(true));
    }

    @Test
    void turfImageUploadCapEnvironmentFailSafeEmailEscapingAndPiiMasking() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        User ownerUser = createUser("imgown", tag, UserRole.OWNER);
        TurfOwner owner = turfOwnerRepository.save(TurfOwner.builder()
                .user(ownerUser).businessName("Img Arena " + tag)
                .addressLine1("Solapur").contactNumber(ownerUser.getPhone())
                .city("Solapur").state("Maharashtra").pinCode("413001")
                .upiId("img" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED).isActive(true).build());
        TurfListing turf = turfListingRepository.save(TurfListing.builder()
                .owner(owner).name("Img Pitch " + tag).address("Addr").city("Solapur").state("Maharashtra").pinCode("413001")
                .sportType(SportType.FOOTBALL).surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("900.00"))
                .openingTime(LocalTime.of(6, 0)).closingTime(LocalTime.of(22, 0))
                .isActive(true).isVerified(true).build());

        String ownerJwt = loginJwt(ownerUser.getEmail());

        // Upload 11 minimal valid PNG files -> rejected with 400 (max 10 images)
        byte[] minimalPng = new byte[]{
                (byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
                0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
                0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
                0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, (byte) 0xC4, (byte) 0x89
        };
        MockMultipartHttpServletRequestBuilder multiReq = multipart("/api/turfs/" + turf.getId() + "/images");
        for (int i = 0; i < 11; i++) {
            multiReq.file(new MockMultipartFile("images", "img" + i + ".png", "image/png", minimalPng));
        }
        multiReq.header("Authorization", "Bearer " + ownerJwt);
        mockMvc.perform(multiReq).andExpect(status().isBadRequest());

        // Email escaping neutralizes <script> tag & ValidationUtil masks PII cleanly
        assertEquals("pl***@example.com", ValidationUtil.maskEmail("player@example.com"));
        JavaMailSender sender = mock(JavaMailSender.class);
        MimeMessage mime = new MimeMessage(Session.getDefaultInstance(new Properties()));
        when(sender.createMimeMessage()).thenReturn(mime);
        EmailService emailService = new EmailService(sender);
        ReflectionTestUtils.setField(emailService, "fromEmail", "noreply@solapurturf.local");
        emailService.sendBookingCancellation(
                "player@example.com",
                "<script>alert(1)</script>",
                "Arena & <b>Club</b>",
                "2026-12-20",
                "<img src=x onerror=alert(2)>");
        verify(sender).send(mime);
        String html = extractHtmlContent(mime);
        assertFalse(html.contains("<script>"));
        assertTrue(html.contains("&lt;script&gt;alert(1)&lt;/script&gt;"));

        // DatabaseBackupService sanitizes error messages without exposing raw DB URL/exception stack
        DatabaseBackupService backupService = new DatabaseBackupService();
        ReflectionTestUtils.setField(backupService, "dbUrl", "jdbc:postgresql://localhost:5432/nonexistent_backup_test_db");
        ReflectionTestUtils.setField(backupService, "dbUsername", "invalid_user");
        ReflectionTestUtils.setField(backupService, "dbPassword", "secret_pw_123");
        ReflectionTestUtils.setField(backupService, "localBackupDir", System.getProperty("java.io.tmpdir") + "/turf_bak_test");
        String backupMsg = backupService.runBackupFlow();
        assertTrue(backupMsg.startsWith("Backup failed"));
        assertFalse(backupMsg.contains("secret_pw_123"));

        // EnvironmentValidator aborts on unprofiled default with weak secrets/placeholders
        MockEnvironment defaultEnv = new MockEnvironment();
        EnvironmentValidator validator = new EnvironmentValidator(defaultEnv);
        ReflectionTestUtils.setField(validator, "jwtSecret", "dev-only-change-me-jwt-secret-key-length-sufficient-123");
        ReflectionTestUtils.setField(validator, "razorpayKeyId", "rzp_test_1DP5mmOlF5G5ag");
        ReflectionTestUtils.setField(validator, "razorpayKeySecret", "secret");
        ReflectionTestUtils.setField(validator, "razorpayWebhookSecret", "your_webhook_secret");
        ReflectionTestUtils.setField(validator, "datasourceUrl", "jdbc:postgresql://localhost:5432/turf_booking_db");
        ReflectionTestUtils.setField(validator, "datasourceUsername", "postgres");
        ReflectionTestUtils.setField(validator, "datasourcePassword", "postgres");
        ReflectionTestUtils.setField(validator, "allowedOrigins", "*");
        assertThrows(IllegalStateException.class, validator::validateOnStartup);
    }

    private String extractHtmlContent(Part part) throws Exception {
        Object content = part.getContent();
        if (content instanceof String s) {
            return s;
        }
        if (content instanceof Multipart mp) {
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < mp.getCount(); i++) {
                sb.append(extractHtmlContent(mp.getBodyPart(i)));
            }
            return sb.toString();
        }
        return "";
    }
}
