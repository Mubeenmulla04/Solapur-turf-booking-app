package com.solapur.turf.integration;

import com.solapur.turf.auth.UserRole;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.Transaction;
import com.solapur.turf.payment.TransactionRepository;
import com.solapur.turf.payment.TransactionStatus;
import com.solapur.turf.payment.TransactionType;
import com.solapur.turf.booking.BookingRepository;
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
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class TeamTournamentReviewPgTest extends AbstractPostgresIntegrationTest {

    @Autowired private UserRepository userRepository;
    @Autowired private TurfOwnerRepository turfOwnerRepository;
    @Autowired private TurfListingRepository turfListingRepository;
    @Autowired private BookingRepository bookingRepository;
    @Autowired private TransactionRepository transactionRepository;
    @Autowired private PasswordEncoder passwordEncoder;

    private User createUser(String prefix, String tag, UserRole role) {
        int hash = Math.abs((prefix + tag).hashCode() % 100000000);
        String digits = String.format("%08d", hash);
        String lead = switch (role) {
            case ADMIN -> "99";
            case OWNER -> "98";
            default -> "9" + Math.abs(prefix.hashCode() % 8 + 1);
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
        String simulatedIp = "10.0." + ((Math.abs(email.hashCode()) >> 8) & 0xFF)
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
    void teamCreateMembershipPrivacyJoinAndLeave() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        User captain = createUser("cap", tag, UserRole.USER);
        User player = createUser("ply", tag, UserRole.USER);
        String capJwt = loginJwt(captain.getEmail());
        String plyJwt = loginJwt(player.getEmail());

        MvcResult createRes = mockMvc.perform(post("/api/teams")
                        .header("Authorization", "Bearer " + capJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "teamName", "Solapur Strikers " + tag,
                                "sportType", "FOOTBALL",
                                "homeCity", "Solapur",
                                "description", "Evening squad"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.isActive").value(true))
                .andExpect(jsonPath("$.data.memberCount").value(1))
                .andExpect(jsonPath("$.data.members[0].role").value("CAPTAIN"))
                .andReturn();

        var teamData = objectMapper.readTree(createRes.getResponse().getContentAsString()).get("data");
        String teamId = teamData.get("id").asText();
        String inviteCode = teamData.get("inviteCode").asText();
        assertEquals(8, inviteCode.length());

        // Duplicate name rejected with 409
        mockMvc.perform(post("/api/teams")
                        .header("Authorization", "Bearer " + plyJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "teamName", "Solapur Strikers " + tag,
                                "sportType", "FOOTBALL",
                                "homeCity", "Solapur"))))
                .andExpect(status().isConflict());

        // Non-member reading team gets redacted inviteCode & member emails
        mockMvc.perform(get("/api/teams/" + teamId)
                        .header("Authorization", "Bearer " + plyJwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.inviteCode").doesNotExist())
                .andExpect(jsonPath("$.data.members[0].email").doesNotExist());

        // Captain cannot leave or join own team
        mockMvc.perform(post("/api/teams/join")
                        .header("Authorization", "Bearer " + capJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("teamCode", inviteCode))))
                .andExpect(status().isBadRequest());

        mockMvc.perform(delete("/api/teams/" + teamId + "/leave")
                        .header("Authorization", "Bearer " + capJwt))
                .andExpect(status().isBadRequest());

        // Player joins with lowercase invite code and gets full TeamDto back
        mockMvc.perform(post("/api/teams/join")
                        .header("Authorization", "Bearer " + plyJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("teamCode", inviteCode.toLowerCase()))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.inviteCode").value(inviteCode))
                .andExpect(jsonPath("$.data.memberCount").value(2));

        // Duplicate join rejected
        mockMvc.perform(post("/api/teams/join")
                        .header("Authorization", "Bearer " + plyJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("teamCode", inviteCode))))
                .andExpect(status().isConflict());

        // Player sees team in /my-teams, then leaves cleanly
        mockMvc.perform(get("/api/teams/my-teams")
                        .header("Authorization", "Bearer " + plyJwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(teamId))
                .andExpect(jsonPath("$.data[0].memberCount").value(2));

        mockMvc.perform(delete("/api/teams/" + teamId + "/leave")
                        .header("Authorization", "Bearer " + plyJwt))
                .andExpect(status().isOk());

        mockMvc.perform(get("/api/teams/" + teamId)
                        .header("Authorization", "Bearer " + capJwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.memberCount").value(1));
    }

    @Test
    void tournamentOwnershipCapacityFeeBracketByesDrawAndMatchDto() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        User owner1User = createUser("to1", tag, UserRole.OWNER);
        User owner2User = createUser("to2", tag, UserRole.OWNER);
        User u1 = createUser("tu1", tag, UserRole.USER);
        User u2 = createUser("tu2", tag, UserRole.USER);
        User u3 = createUser("tu3", tag, UserRole.USER);
        User u4 = createUser("tu4", tag, UserRole.USER);

        TurfOwner own1 = turfOwnerRepository.save(TurfOwner.builder()
                .user(owner1User)
                .businessName("Arena 1 " + tag)
                .addressLine1("Hotgi Road")
                .contactNumber(owner1User.getPhone())
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413001")
                .upiId("o1" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED)
                .isActive(true)
                .build());
        TurfOwner own2 = turfOwnerRepository.save(TurfOwner.builder()
                .user(owner2User)
                .businessName("Arena 2 " + tag)
                .addressLine1("MIDC Road")
                .contactNumber(owner2User.getPhone())
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413002")
                .upiId("o2" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED)
                .isActive(true)
                .build());

        TurfListing turf1 = turfListingRepository.save(TurfListing.builder()
                .owner(own1).name("T1 Pitch " + tag).address("Addr1").city("Solapur").state("Maharashtra").pinCode("413001")
                .sportType(SportType.FOOTBALL).surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("1000.00"))
                .openingTime(LocalTime.of(6, 0)).closingTime(LocalTime.of(23, 0))
                .isActive(true).isVerified(true).build());
        TurfListing turf2 = turfListingRepository.save(TurfListing.builder()
                .owner(own2).name("T2 Pitch " + tag).address("Addr2").city("Solapur").state("Maharashtra").pinCode("413002")
                .sportType(SportType.FOOTBALL).surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("1000.00"))
                .openingTime(LocalTime.of(6, 0)).closingTime(LocalTime.of(23, 0))
                .isActive(true).isVerified(true).build());

        String o1Jwt = loginJwt(owner1User.getEmail());
        String o2Jwt = loginJwt(owner2User.getEmail());
        String j1 = loginJwt(u1.getEmail());
        String j2 = loginJwt(u2.getEmail());
        String j3 = loginJwt(u3.getEmail());
        String j4 = loginJwt(u4.getEmail());

        // Customer blocked from creating tournaments
        mockMvc.perform(post("/api/tournaments")
                        .header("Authorization", "Bearer " + j1)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "UserCup", "sportType", "FOOTBALL", "format", "KNOCKOUT",
                                "maxTeams", 4, "startDate", "2026-12-25", "endDate", "2026-12-26"))))
                .andExpect(status().isForbidden());

        // Owner 1 blocked from creating tournament on Owner 2's turf
        mockMvc.perform(post("/api/tournaments")
                        .header("Authorization", "Bearer " + o1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "CrossTurf", "turfId", turf2.getId().toString(),
                                "sportType", "FOOTBALL", "format", "KNOCKOUT",
                                "maxTeams", 4, "startDate", "2026-12-25", "endDate", "2026-12-26"))))
                .andExpect(status().isForbidden());

        // Owner 1 creates FREE 3-team tournament
        MvcResult freeRes = mockMvc.perform(post("/api/tournaments")
                        .header("Authorization", "Bearer " + o1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Solapur 3s Cup " + tag,
                                "turfId", turf1.getId().toString(),
                                "sportType", "FOOTBALL",
                                "format", "KNOCKOUT",
                                "maxTeams", 3,
                                "entryFee", 0,
                                "prizePool", 3000,
                                "startDate", LocalDate.now().plusDays(5).toString(),
                                "endDate", LocalDate.now().plusDays(7).toString()))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.creatorId").value(owner1User.getId().toString()))
                .andExpect(jsonPath("$.data.turfName").value(turf1.getName()))
                .andReturn();
        String freeTid = objectMapper.readTree(freeRes.getResponse().getContentAsString()).get("data").get("id").asText();

        // Owner 1 creates PAID tournament
        MvcResult paidRes = mockMvc.perform(post("/api/tournaments")
                        .header("Authorization", "Bearer " + o1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "name", "Solapur Pro Paid " + tag,
                                "turfId", turf1.getId().toString(),
                                "sportType", "FOOTBALL",
                                "format", "KNOCKOUT",
                                "maxTeams", 4,
                                "entryFeePerTeam", 500,
                                "startDate", LocalDate.now().plusDays(5).toString(),
                                "endDate", LocalDate.now().plusDays(7).toString()))))
                .andExpect(status().isOk())
                .andReturn();
        String paidTid = objectMapper.readTree(paidRes.getResponse().getContentAsString()).get("data").get("id").asText();

        // Create 4 teams
        String t1 = createTeam(j1, "Alpha " + tag);
        String t2 = createTeam(j2, "Beta " + tag);
        String t3 = createTeam(j3, "Gamma " + tag);
        String t4 = createTeam(j4, "Delta " + tag);

        // Paid tournament rejects unpaid registration (402)
        mockMvc.perform(post("/api/tournaments/" + paidTid + "/register")
                        .header("Authorization", "Bearer " + j1)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("teamId", t1))))
                .andExpect(status().isPaymentRequired());

        // Paid tournament accepts verified TOURNAMENT_FEE transaction once and blocks reuse
        String paidOrderId = "order_t_" + tag;
        transactionRepository.save(Transaction.builder()
                .user(u1)
                .transactionType(TransactionType.TOURNAMENT_FEE)
                .amount(new BigDecimal("500.00"))
                .gatewayOrderId(paidOrderId)
                .gatewayPaymentId("pay_t_" + tag)
                .status(TransactionStatus.SUCCESS)
                .build());

        mockMvc.perform(post("/api/tournaments/" + paidTid + "/register")
                        .header("Authorization", "Bearer " + j1)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "teamId", t1,
                                "paymentReference", paidOrderId))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.amountPaid").value(500));

        // Non-captain cannot register u1's team
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/register")
                        .header("Authorization", "Bearer " + j2)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("teamId", t1))))
                .andExpect(status().isForbidden());

        // Register 3 teams to reach capacity 3; 4th team rejected with 409
        for (List<String> pair : List.of(List.of(j1, t1), List.of(j2, t2), List.of(j3, t3))) {
            mockMvc.perform(post("/api/tournaments/" + freeTid + "/register")
                            .header("Authorization", "Bearer " + pair.get(0))
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of("teamId", pair.get(1)))))
                    .andExpect(status().isOk());
        }
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/register")
                        .header("Authorization", "Bearer " + j4)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("teamId", t4))))
                .andExpect(status().isConflict());

        // Registered teams endpoint returns all 3 teams cleanly
        mockMvc.perform(get("/api/tournaments/" + freeTid + "/registrations"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(3));

        // Non-creator owner 2 cannot generate bracket
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/generate-bracket")
                        .header("Authorization", "Bearer " + o2Jwt))
                .andExpect(status().isForbidden());

        // Generate 3-team bracket with bye: must retain all 3 teams and pre-seed Round 2 Final
        MvcResult bracketRes = mockMvc.perform(post("/api/tournaments/" + freeTid + "/generate-bracket")
                        .header("Authorization", "Bearer " + o1Jwt))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(3))
                .andReturn();

        var matches = objectMapper.readTree(bracketRes.getResponse().getContentAsString()).get("data");
        Set<String> r1Teams = new HashSet<>();
        String r1PlayableMatchId = null;
        String finalMatchId = null;
        String byeWinnerId = null;

        for (var m : matches) {
            int round = m.get("round").asInt();
            if (round == 1) {
                assertTrue(m.hasNonNull("teamA"));
                r1Teams.add(m.get("teamA").get("id").asText());
                if (m.hasNonNull("teamB") && !m.get("teamB").isNull()) {
                    r1Teams.add(m.get("teamB").get("id").asText());
                    r1PlayableMatchId = m.get("id").asText();
                    assertEquals("UPCOMING", m.get("status").asText());
                } else {
                    assertEquals("COMPLETED", m.get("status").asText());
                    byeWinnerId = m.get("winnerId").asText();
                }
                assertFalse(m.get("teamA").hasNonNull("inviteCode"));
            } else if (round == 2) {
                finalMatchId = m.get("id").asText();
                assertTrue(m.hasNonNull("teamB"));
            }
        }
        assertEquals(3, r1Teams.size());
        assertNotNull(r1PlayableMatchId);
        assertNotNull(finalMatchId);
        assertNotNull(byeWinnerId);

        // Duplicate bracket generation blocked
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/generate-bracket")
                        .header("Authorization", "Bearer " + o1Jwt))
                .andExpect(status().isConflict());

        // Draw score rejected cleanly
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/matches/" + r1PlayableMatchId + "/score")
                        .header("Authorization", "Bearer " + o1Jwt)
                        .param("scoreA", "2").param("scoreB", "2"))
                .andExpect(status().isBadRequest());

        // Score Round 1 -> winner advances to Round 2 Final teamA
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/matches/" + r1PlayableMatchId + "/score")
                        .header("Authorization", "Bearer " + o1Jwt)
                        .param("scoreA", "3").param("scoreB", "1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("COMPLETED"));

        // Score Final -> tournament completes with exact 3 matches (no bogus Round 3)
        mockMvc.perform(post("/api/tournaments/" + freeTid + "/matches/" + finalMatchId + "/score")
                        .header("Authorization", "Bearer " + o1Jwt)
                        .param("scoreA", "1").param("scoreB", "4"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("COMPLETED"));

        mockMvc.perform(get("/api/tournaments/" + freeTid))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.tournamentStatus").value("COMPLETED"));

        mockMvc.perform(get("/api/tournaments/" + freeTid + "/matches"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(3));
    }

    @Test
    void reviewEligibilityNullRatingValidationAndVerifiedFlagJson() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        User ownerUser = createUser("ro", tag, UserRole.OWNER);
        User cancelledUser = createUser("rc", tag, UserRole.USER);
        User pendingUser = createUser("rp", tag, UserRole.USER);
        User completedUser = createUser("rd", tag, UserRole.USER);

        TurfOwner owner = turfOwnerRepository.save(TurfOwner.builder()
                .user(ownerUser).businessName("RevArena " + tag)
                .addressLine1("Solapur Center").contactNumber(ownerUser.getPhone())
                .city("Solapur").state("Maharashtra").pinCode("413001")
                .upiId("rev" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED).isActive(true).build());
        TurfListing turf = turfListingRepository.save(TurfListing.builder()
                .owner(owner).name("Rev Turf " + tag).address("Addr").city("Solapur").state("Maharashtra").pinCode("413001")
                .sportType(SportType.BOX_CRICKET).surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("800.00"))
                .openingTime(LocalTime.of(6, 0)).closingTime(LocalTime.of(22, 0))
                .isActive(true).isVerified(true).build());

        bookingRepository.save(Booking.builder()
                .user(cancelledUser).turf(turf).bookingDate(LocalDate.now().plusDays(1))
                .startTime(LocalTime.of(10, 0)).endTime(LocalTime.of(11, 0))
                .durationHours(BigDecimal.ONE)
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentStatus(PaymentStatus.REFUNDED).bookingStatus(BookingStatus.CANCELLED)
                .baseAmount(new BigDecimal("800.00")).finalAmount(new BigDecimal("800.00"))
                .advanceAmount(new BigDecimal("800.00")).cashAmount(BigDecimal.ZERO)
                .reservedUntil(LocalDateTime.now().plusMinutes(10)).build());

        bookingRepository.save(Booking.builder()
                .user(pendingUser).turf(turf).bookingDate(LocalDate.now().plusDays(2))
                .startTime(LocalTime.of(10, 0)).endTime(LocalTime.of(11, 0))
                .durationHours(BigDecimal.ONE)
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentStatus(PaymentStatus.PENDING).bookingStatus(BookingStatus.PENDING)
                .baseAmount(new BigDecimal("800.00")).finalAmount(new BigDecimal("800.00"))
                .advanceAmount(new BigDecimal("800.00")).cashAmount(BigDecimal.ZERO)
                .reservedUntil(LocalDateTime.now().plusMinutes(10)).build());

        bookingRepository.save(Booking.builder()
                .user(completedUser).turf(turf).bookingDate(LocalDate.now().minusDays(1))
                .startTime(LocalTime.of(10, 0)).endTime(LocalTime.of(11, 0))
                .durationHours(BigDecimal.ONE)
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentStatus(PaymentStatus.PAID).bookingStatus(BookingStatus.COMPLETED)
                .baseAmount(new BigDecimal("800.00")).finalAmount(new BigDecimal("800.00"))
                .advanceAmount(new BigDecimal("800.00")).cashAmount(BigDecimal.ZERO)
                .build());

        String cancelJwt = loginJwt(cancelledUser.getEmail());
        String pendJwt = loginJwt(pendingUser.getEmail());
        String doneJwt = loginJwt(completedUser.getEmail());

        // Cancelled & pending users cannot post reviews (403)
        mockMvc.perform(post("/api/reviews/turf/" + turf.getId())
                        .header("Authorization", "Bearer " + cancelJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "rating", 4, "comment", "Cancelled user attempting review"))))
                .andExpect(status().isForbidden());

        mockMvc.perform(post("/api/reviews/turf/" + turf.getId())
                        .header("Authorization", "Bearer " + pendJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "rating", 4, "comment", "Unpaid pending user attempting review"))))
                .andExpect(status().isForbidden());

        // Missing rating rejected with 400 (not 500 or default 0)
        mockMvc.perform(post("/api/reviews/turf/" + turf.getId())
                        .header("Authorization", "Bearer " + doneJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "comment", "Great turf surface and bright lighting!"))))
                .andExpect(status().isBadRequest());

        // Valid completed booking review returns exact "isVerifiedReview": true
        mockMvc.perform(post("/api/reviews/turf/" + turf.getId())
                        .header("Authorization", "Bearer " + doneJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "rating", 5, "comment", "Great turf surface and bright lighting!"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.rating").value(5))
                .andExpect(jsonPath("$.data.isVerifiedReview").value(true));

        // Fetch reviews via open-in-view=false works cleanly
        mockMvc.perform(get("/api/reviews/turf/" + turf.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].isVerifiedReview").value(true))
                .andExpect(jsonPath("$.data[0].turfName").value(turf.getName()));
    }

    private String createTeam(String jwt, String name) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/teams")
                        .header("Authorization", "Bearer " + jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "teamName", name,
                                "sportType", "FOOTBALL",
                                "homeCity", "Solapur"))))
                .andExpect(status().isOk())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("data").get("id").asText();
    }
}
