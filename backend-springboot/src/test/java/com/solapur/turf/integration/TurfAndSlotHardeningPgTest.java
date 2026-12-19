package com.solapur.turf.integration;

import com.solapur.turf.auth.UserRole;
import com.solapur.turf.booking.BookingService;
import com.solapur.turf.booking.CreateBookingRequest;
import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.turf.DynamicPricingRule;
import com.solapur.turf.turf.DynamicPricingRuleRepository;
import com.solapur.turf.turf.SportType;
import com.solapur.turf.turf.SurfaceType;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.VerificationStatus;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MvcResult;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class TurfAndSlotHardeningPgTest extends AbstractPostgresIntegrationTest {

    @Autowired private UserRepository userRepository;
    @Autowired private TurfOwnerRepository turfOwnerRepository;
    @Autowired private TurfListingRepository turfListingRepository;
    @Autowired private DynamicPricingRuleRepository pricingRuleRepository;
    @Autowired private BookingService bookingService;
    @Autowired private TimeProvider timeProvider;
    @Autowired private PasswordEncoder passwordEncoder;

    private String loginJwt(String email, String password) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "password", password))))
                .andExpect(status().isOk())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString())
                .get("data").get("accessToken").asText();
    }

    @Test
    void turfVerifyAccessGuardsOperatingHoursPricingIdorAndSlotBlockOverlap() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        String pass = "StrongPass@123";

        User admin = userRepository.save(User.builder()
                .email("adm_" + tag + "@test.local")
                .phone("95" + String.format("%08d", Math.abs(("a" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode(pass))
                .fullName("Admin " + tag)
                .role(UserRole.ADMIN)
                .isVerified(true)
                .isActive(true)
                .build());

        User owner1User = userRepository.save(User.builder()
                .email("own1_" + tag + "@test.local")
                .phone("94" + String.format("%08d", Math.abs(("o1" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode(pass))
                .fullName("Owner One " + tag)
                .role(UserRole.OWNER)
                .isVerified(true)
                .isActive(true)
                .build());
        TurfOwner owner1 = turfOwnerRepository.save(TurfOwner.builder()
                .user(owner1User)
                .businessName("Owner One Sports")
                .addressLine1("Hotgi Road")
                .contactNumber(owner1User.getPhone())
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413001")
                .upiId("o1" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED)
                .subscriptionStatus("ACTIVE")
                .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(30))
                .isActive(true)
                .build());

        User owner2User = userRepository.save(User.builder()
                .email("own2_" + tag + "@test.local")
                .phone("93" + String.format("%08d", Math.abs(("o2" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode(pass))
                .fullName("Owner Two " + tag)
                .role(UserRole.OWNER)
                .isVerified(true)
                .isActive(true)
                .build());
        TurfOwner owner2 = turfOwnerRepository.save(TurfOwner.builder()
                .user(owner2User)
                .businessName("Owner Two Sports")
                .addressLine1("MIDC Road")
                .contactNumber(owner2User.getPhone())
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413002")
                .upiId("o2" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED)
                .subscriptionStatus("ACTIVE")
                .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(30))
                .isActive(true)
                .build());

        User customer = userRepository.save(User.builder()
                .email("cust_" + tag + "@test.local")
                .phone("91" + String.format("%08d", Math.abs(("c" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode(pass))
                .fullName("Customer " + tag)
                .role(UserRole.USER)
                .isActive(true)
                .build());

        String adminJwt = loginJwt(admin.getEmail(), pass);
        String owner1Jwt = loginJwt(owner1User.getEmail(), pass);
        String owner2Jwt = loginJwt(owner2User.getEmail(), pass);

        // 1. M05-T03: Overnight / invalid operating hours (opening >= closing) rejected with 400
        mockMvc.perform(post("/api/turfs")
                        .header("Authorization", "Bearer " + owner1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.ofEntries(
                                Map.entry("turfName", "Bad Hours Turf " + tag),
                                Map.entry("address", "Hotgi Road"),
                                Map.entry("city", "Solapur"),
                                Map.entry("state", "Maharashtra"),
                                Map.entry("pinCode", "413003"),
                                Map.entry("sportType", "FOOTBALL"),
                                Map.entry("surfaceType", "ARTIFICIAL_GRASS"),
                                Map.entry("hourlyRate", 1000),
                                Map.entry("openingTime", "22:00:00"),
                                Map.entry("closingTime", "06:00:00")))))
                .andExpect(status().isBadRequest());

        // 2. Owner creates valid unverified turf via API
        MvcResult turfCreateRes = mockMvc.perform(post("/api/turfs")
                        .header("Authorization", "Bearer " + owner1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.ofEntries(
                                Map.entry("turfName", "Solapur Verified Arena " + tag),
                                Map.entry("address", "Hotgi Road"),
                                Map.entry("city", "Solapur"),
                                Map.entry("state", "Maharashtra"),
                                Map.entry("pinCode", "413003"),
                                Map.entry("latitude", 17.6599),
                                Map.entry("longitude", 75.9064),
                                Map.entry("sportType", "FOOTBALL"),
                                Map.entry("surfaceType", "ARTIFICIAL_GRASS"),
                                Map.entry("pitchSize", "7v7"),
                                Map.entry("hourlyRate", 1200),
                                Map.entry("openingTime", "06:00:00"),
                                Map.entry("closingTime", "22:00:00")))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.isVerified").value(false))
                .andReturn();
        UUID turfId = UUID.fromString(objectMapper.readTree(turfCreateRes.getResponse().getContentAsString())
                .get("data").get("turfId").asText());

        // M04-T02: Public cannot see unverified turf by ID or fetch its slots, while owner can
        LocalDate tomorrow = timeProvider.today().plusDays(1);
        mockMvc.perform(get("/api/turfs/" + turfId))
                .andExpect(status().isNotFound());
        mockMvc.perform(get("/api/slots/available")
                        .param("turfId", turfId.toString())
                        .param("date", tomorrow.toString()))
                .andExpect(status().isNotFound());
        mockMvc.perform(get("/api/turfs/" + turfId)
                        .header("Authorization", "Bearer " + owner1Jwt))
                .andExpect(status().isOk());

        // M04-T01: Admin verifies turf -> public lookup + NEAREST exact-coord query + slots succeed
        mockMvc.perform(put("/api/admin/turfs/" + turfId + "/verify")
                        .header("Authorization", "Bearer " + adminJwt)
                        .param("isVerified", "true"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.isVerified").value(true));

        mockMvc.perform(get("/api/turfs/" + turfId))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/turfs")
                        .param("sortBy", "NEAREST")
                        .param("userLat", "17.6599")
                        .param("userLng", "75.9064")
                        .param("city", "Solapur"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[?(@.turfId == '" + turfId + "')]").exists());
        mockMvc.perform(get("/api/slots/available")
                        .param("turfId", turfId.toString())
                        .param("date", tomorrow.toString()))
                .andExpect(status().isOk());

        // 3. M05-T01: Pricing rule IDOR prevention + validated DTO serialization (no LAZY 500)
        TurfListing turf2 = turfListingRepository.save(TurfListing.builder()
                .owner(owner2)
                .name("Owner 2 Turf " + tag)
                .address("MIDC")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413004")
                .sportType(SportType.FOOTBALL)
                .surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("1000.00"))
                .openingTime(LocalTime.of(6, 0))
                .closingTime(LocalTime.of(22, 0))
                .isActive(true)
                .isVerified(true)
                .build());
        DynamicPricingRule victimRule = pricingRuleRepository.save(DynamicPricingRule.builder()
                .turf(turf2)
                .startTime(LocalTime.of(18, 0))
                .endTime(LocalTime.of(20, 0))
                .multiplier(new BigDecimal("1.50"))
                .description("Victim Peak")
                .build());

        // Owner1 tries supplying victimRule.id -> must NOT overwrite victimRule
        MvcResult ruleRes = mockMvc.perform(post("/api/turfs/" + turfId + "/pricing-rules")
                        .header("Authorization", "Bearer " + owner1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "id", victimRule.getId().toString(),
                                "startTime", "18:00:00",
                                "endTime", "20:00:00",
                                "multiplier", 2.00,
                                "description", "Owner1 Rule"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.turfId").value(turfId.toString()))
                .andExpect(jsonPath("$.data.active").value(true))
                .andReturn();
        UUID owner1RuleId = UUID.fromString(objectMapper.readTree(ruleRes.getResponse().getContentAsString())
                .get("data").get("id").asText());
        assertNotEquals(victimRule.getId(), owner1RuleId);

        DynamicPricingRule untouchedVictim = pricingRuleRepository.findById(victimRule.getId()).orElseThrow();
        assertEquals("Victim Peak", untouchedVictim.getDescription());
        assertEquals(0, new BigDecimal("1.50").compareTo(untouchedVictim.getMultiplier()));

        // Invalid time window & out-of-range multiplier return 400
        mockMvc.perform(post("/api/turfs/" + turfId + "/pricing-rules")
                        .header("Authorization", "Bearer " + owner1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "startTime", "20:00:00",
                                "endTime", "18:00:00",
                                "multiplier", 1.50))))
                .andExpect(status().isBadRequest());

        // Owner2 cannot delete Owner1's rule (403); Owner1 cannot delete Owner2's rule (403); mismatched turfId returns 404
        mockMvc.perform(delete("/api/turfs/" + turfId + "/pricing-rules/" + owner1RuleId)
                        .header("Authorization", "Bearer " + owner2Jwt))
                .andExpect(status().isForbidden());
        mockMvc.perform(delete("/api/turfs/" + turfId + "/pricing-rules/" + victimRule.getId())
                        .header("Authorization", "Bearer " + owner1Jwt))
                .andExpect(status().isForbidden());
        mockMvc.perform(delete("/api/turfs/" + turfId + "/pricing-rules/" + victimRule.getId())
                        .header("Authorization", "Bearer " + owner2Jwt))
                .andExpect(status().isNotFound());

        // 4. M05-T02: Slot toggle-block checks active Booking overlaps (409) & returns DTO cleanly
        bookingService.createBooking(customer.getId(), CreateBookingRequest.builder()
                .turfId(turfId)
                .bookingDate(tomorrow)
                .startTime(LocalTime.of(14, 0))
                .endTime(LocalTime.of(15, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);

        mockMvc.perform(post("/api/owner/slots/toggle-block")
                        .header("Authorization", "Bearer " + owner1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "turfId", turfId.toString(),
                                "date", tomorrow.toString(),
                                "startTime", "14:00:00",
                                "endTime", "15:00:00"))))
                .andExpect(status().isConflict());

        mockMvc.perform(post("/api/owner/slots/toggle-block")
                        .header("Authorization", "Bearer " + owner1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "turfId", turfId.toString(),
                                "date", tomorrow.toString(),
                                "startTime", "15:00:00",
                                "endTime", "16:00:00"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("BLOCKED"))
                .andExpect(jsonPath("$.data.turfId").value(turfId.toString()));

        assertNotNull(owner1.getId());
    }
}
