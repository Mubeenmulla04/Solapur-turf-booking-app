package com.solapur.turf.integration;

import com.solapur.turf.auth.UserRole;
import com.solapur.turf.booking.*;
import com.solapur.turf.commission.CommissionCalculationService;
import com.solapur.turf.commission.CommissionRecord;
import com.solapur.turf.commission.CommissionRecordRepository;
import com.solapur.turf.config.CashfreeConfig;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.*;
import com.solapur.turf.refund.RefundDto;
import com.solapur.turf.refund.RefundService;
import com.solapur.turf.refund.RefundStatus;
import com.solapur.turf.settlement.*;
import com.solapur.turf.turf.*;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import org.json.JSONObject;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MvcResult;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class CashfreePaymentAndEasySplitPgTest extends AbstractPostgresIntegrationTest {

    @Autowired private UserRepository userRepository;
    @Autowired private TurfOwnerRepository turfOwnerRepository;
    @Autowired private TurfListingRepository turfListingRepository;
    @Autowired private BookingService bookingService;
    @Autowired private BookingRepository bookingRepository;
    @Autowired private CashfreeApiClient cashfreeApiClient;
    @Autowired private CashfreeConfig cashfreeConfig;
    @Autowired private CashfreePaymentService cashfreePaymentService;
    @Autowired private PaymentOrderRepository paymentOrderRepository;
    @Autowired private PaymentTransactionRepository paymentTransactionRepository;
    @Autowired private PaymentSplitRepository paymentSplitRepository;
    @Autowired private CommissionRecordRepository commissionRecordRepository;
    @Autowired private CommissionCalculationService commissionCalculationService;
    @Autowired private VendorAccountRepository vendorAccountRepository;
    @Autowired private SettlementRecordRepository settlementRecordRepository;
    @Autowired private WebhookEventRepository webhookEventRepository;
    @Autowired private PaymentExceptionRepository paymentExceptionRepository;
    @Autowired private RefundService refundService;
    @Autowired private PasswordEncoder passwordEncoder;
    @Autowired private TimeProvider timeProvider;

    private record Fixture(User admin, User ownerUser, TurfOwner owner, TurfListing turf, User player, User otherPlayer,
                           User ownerBUser, TurfOwner ownerB) {}

    private Fixture createFixture(String tag) {
        User admin = userRepository.save(User.builder()
                .email("cf_admin_" + tag + "@test.local")
                .phone("90" + numericTag("a" + tag))
                .passwordHash(passwordEncoder.encode("Admin@123"))
                .fullName("CF Admin " + tag)
                .role(UserRole.ADMIN)
                .isActive(true)
                .isVerified(true)
                .build());

        User ownerUser = userRepository.save(User.builder()
                .email("cf_owner_" + tag + "@test.local")
                .phone("91" + numericTag("o1" + tag))
                .passwordHash(passwordEncoder.encode("Owner@123"))
                .fullName("CF Owner " + tag)
                .role(UserRole.OWNER)
                .isActive(true)
                .isVerified(true)
                .build());

        TurfOwner owner = turfOwnerRepository.save(TurfOwner.builder()
                .user(ownerUser)
                .businessName("CF Arena " + tag)
                .contactNumber("9876543210")
                .addressLine1("Hotgi Road")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413003")
                .upiId("arena" + tag + "@ybl")
                .panNumber("ABCDE1234F")
                .verificationStatus(VerificationStatus.APPROVED)
                .subscriptionStatus("ACTIVE")
                .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(30))
                .isActive(true)
                .build());

        User ownerBUser = userRepository.save(User.builder()
                .email("cf_ownerb_" + tag + "@test.local")
                .phone("95" + numericTag("o2" + tag))
                .passwordHash(passwordEncoder.encode("Owner@123"))
                .fullName("CF Owner B " + tag)
                .role(UserRole.OWNER)
                .isActive(true)
                .isVerified(true)
                .build());

        TurfOwner ownerB = turfOwnerRepository.save(TurfOwner.builder()
                .user(ownerBUser)
                .businessName("CF Arena B " + tag)
                .contactNumber("9876543211")
                .addressLine1("Vijapur Road")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413004")
                .upiId("arenab" + tag + "@ybl")
                .verificationStatus(VerificationStatus.APPROVED)
                .subscriptionStatus("ACTIVE")
                .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(30))
                .isActive(true)
                .build());

        TurfListing turf = turfListingRepository.save(TurfListing.builder()
                .owner(owner)
                .name("CF Turf " + tag)
                .address("Saat Rasta")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413001")
                .sportType(SportType.FOOTBALL)
                .surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("1000.00"))
                .openingTime(LocalTime.of(6, 0))
                .closingTime(LocalTime.of(23, 0))
                .isActive(true)
                .isVerified(true)
                .build());

        User player = userRepository.save(User.builder()
                .email("cf_player_" + tag + "@test.local")
                .phone("92" + numericTag("p1" + tag))
                .passwordHash(passwordEncoder.encode("Player@123"))
                .fullName("CF Player " + tag)
                .role(UserRole.USER)
                .isActive(true)
                .build());

        User otherPlayer = userRepository.save(User.builder()
                .email("cf_other_" + tag + "@test.local")
                .phone("93" + numericTag("p2" + tag))
                .passwordHash(passwordEncoder.encode("Player@123"))
                .fullName("CF Other " + tag)
                .role(UserRole.USER)
                .isActive(true)
                .build());

        return new Fixture(admin, ownerUser, owner, turf, player, otherPlayer, ownerBUser, ownerB);
    }

    @Test
    void fullCashfreeUpiCheckoutEasySplitCommissionAndSplitRefundE2e() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        Fixture fx = createFixture(tag);

        String adminJwt = loginJwt(fx.admin().getEmail(), "Admin@123");
        String ownerJwt = loginJwt(fx.ownerUser().getEmail(), "Owner@123");
        String ownerBJwt = loginJwt(fx.ownerBUser().getEmail(), "Owner@123");
        String playerJwt = loginJwt(fx.player().getEmail(), "Player@123");
        String otherJwt = loginJwt(fx.otherPlayer().getEmail(), "Player@123");

        try {
            // 1. Verify initial 3% global commission setting via Admin API & RBAC enforcement
            mockMvc.perform(get("/api/admin/commission-settings")
                            .header("Authorization", "Bearer " + playerJwt))
                    .andExpect(status().isForbidden());
            mockMvc.perform(put("/api/admin/commission-settings")
                            .header("Authorization", "Bearer " + ownerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"commissionPercentage\": 5.00}"))
                    .andExpect(status().isForbidden());

            mockMvc.perform(get("/api/admin/commission-settings")
                            .header("Authorization", "Bearer " + adminJwt))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.globalCommissionPercentage").value(3.0));

            // 2. Owner Easy Split onboarding (RBAC rejects PLAYER)
            mockMvc.perform(post("/api/owners/cashfree/onboard")
                            .header("Authorization", "Bearer " + playerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{}"))
                    .andExpect(status().isForbidden());

            mockMvc.perform(post("/api/owners/cashfree/onboard")
                            .header("Authorization", "Bearer " + ownerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "accountHolderName", "CF Owner Arena",
                                    "bankAccountNumber", "123456789012",
                                    "ifscCode", "HDFC0001234",
                                    "panNumber", "ABCDE1234F"))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.onboardingStatus").value("ACTIVE"))
                    .andExpect(jsonPath("$.data.kycStatus").value("VERIFIED"))
                    .andExpect(jsonPath("$.data.eligibleForAutoSplit").value(true));

            VendorAccount vendorAccount = vendorAccountRepository.findByTurfOwnerId(fx.owner().getId()).orElseThrow();

            // 3. Create Cashfree booking (₹1,000 -> 3% = ₹30 platform, ₹970 owner)
            LocalDate date = timeProvider.today().plusDays(10);
            BookingDto created = bookingService.createBooking(fx.player().getId(), CreateBookingRequest.builder()
                    .turfId(fx.turf().getId())
                    .bookingDate(date)
                    .startTime(LocalTime.of(10, 0))
                    .endTime(LocalTime.of(11, 0))
                    .paymentMethod(PaymentMethod.FULL_ONLINE)
                    .build(), "bk-cf-" + tag);

            assertEquals("CASHFREE", created.getPaymentProvider());
            assertNotNull(created.getPaymentOrderId());
            assertNotNull(created.getPaymentSessionId());
            assertEquals(0, new BigDecimal("30.00").compareTo(created.getPlatformCommission()));
            assertEquals(0, new BigDecimal("970.00").compareTo(created.getOwnerShare()));

            UUID bookingId = UUID.fromString(created.getBookingId());
            String orderId = created.getPaymentOrderId();

            // 4. Re-invoking create-order for same booking returns same Cashfree order idempotently
            mockMvc.perform(post("/api/payments/cashfree/create-order")
                            .header("Authorization", "Bearer " + playerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "bookingId", bookingId.toString(),
                                    "transactionType", "BOOKING_PAYMENT"))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.orderId").value(orderId))
                    .andExpect(jsonPath("$.data.commissionPercentage").value(3.0))
                    .andExpect(jsonPath("$.data.commissionAmount").value(30.0))
                    .andExpect(jsonPath("$.data.ownerAmount").value(970.0));

            // Amount manipulation attempt MUST be rejected
            mockMvc.perform(post("/api/payments/cashfree/create-order")
                            .header("Authorization", "Bearer " + playerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(objectMapper.writeValueAsString(Map.of(
                                    "bookingId", bookingId.toString(),
                                    "transactionType", "BOOKING_PAYMENT",
                                    "amount", 1.00))))
                    .andExpect(status().isBadRequest());

            // 5. Uncaptured verify MUST NOT confirm booking; wrong user MUST get 403
            mockMvc.perform(post("/api/payments/cashfree/verify")
                            .header("Authorization", "Bearer " + otherJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"orderId\": \"" + orderId + "\"}"))
                    .andExpect(status().isForbidden());

            mockMvc.perform(post("/api/payments/cashfree/verify")
                            .header("Authorization", "Bearer " + playerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"orderId\": \"" + orderId + "\"}"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.verified").value(false))
                    .andExpect(jsonPath("$.data.bookingStatus").value("PENDING"));

            // 6. Seed Cashfree UPI GPay capture and verify server-side
            String cfPayId = "cf_pay_" + tag;
            cashfreeApiClient.seedSimulatedPayment(
                    orderId, cfPayId, "SUCCESS", new BigDecimal("1000.00"), "INR", "upi", "gpay", "UTR" + tag);

            mockMvc.perform(post("/api/payments/cashfree/verify")
                            .header("Authorization", "Bearer " + playerJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"orderId\": \"" + orderId + "\"}"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.verified").value(true))
                    .andExpect(jsonPath("$.data.paymentStatus").value("SUCCESS"))
                    .andExpect(jsonPath("$.data.bookingStatus").value("CONFIRMED"))
                    .andExpect(jsonPath("$.data.splitStatus").value("ALLOCATED"))
                    .andExpect(jsonPath("$.data.commissionAmount").value(30.0))
                    .andExpect(jsonPath("$.data.ownerAmount").value(970.0));

            PaymentSplit split = paymentSplitRepository.findFirstByBookingIdOrderByCreatedAtDesc(bookingId).orElseThrow();
            assertEquals(SplitStatus.ALLOCATED, split.getSplitStatus());
            assertEquals(new BigDecimal("970.00"), split.getOwnerAmount());
            assertEquals(new BigDecimal("30.00"), split.getPlatformAmount());

            // 7. Owner earnings dashboard reflects ₹1000 gross, ₹30 commission, ₹970 net
            mockMvc.perform(get("/api/owners/earnings")
                            .header("Authorization", "Bearer " + ownerJwt))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.totalPaidBookings").value(1))
                    .andExpect(jsonPath("$.data.grossBookingAmount").value(1000.0))
                    .andExpect(jsonPath("$.data.totalCommissionDeducted").value(30.0))
                    .andExpect(jsonPath("$.data.netOwnerEarnings").value(970.0))
                    .andExpect(jsonPath("$.data.effectiveCommissionPercentage").value(3.0))
                    .andExpect(jsonPath("$.data.vendorStatus.eligibleForAutoSplit").value(true));

            // Cross-owner settlement isolation check
            SettlementRecord ownerASettlement = settlementRecordRepository.save(SettlementRecord.builder()
                    .vendor(vendorAccount)
                    .providerSettlementId("cf_stl_" + tag)
                    .settlementAmount(new BigDecimal("970.00"))
                    .settlementStatus(CashfreeSettlementStatus.SETTLED)
                    .settlementDate(timeProvider.nowDateTime())
                    .utr("UTRSTL" + tag)
                    .build());

            mockMvc.perform(get("/api/owners/settlements/" + ownerASettlement.getId())
                            .header("Authorization", "Bearer " + ownerJwt))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.settlementAmount").value(970.0));

            mockMvc.perform(get("/api/owners/settlements/" + ownerASettlement.getId())
                            .header("Authorization", "Bearer " + ownerBJwt))
                    .andExpect(status().isForbidden());

            // 8. Admin updates commission (5% global + 2.5% owner override) — historical snapshot stays 3%!
            mockMvc.perform(put("/api/admin/commission-settings")
                            .header("Authorization", "Bearer " + adminJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"commissionPercentage\": 5.00, \"notes\": \"Seasonal rate\"}"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.globalCommissionPercentage").value(5.0));

            mockMvc.perform(put("/api/admin/owners/" + fx.owner().getId() + "/commission-settings")
                            .header("Authorization", "Bearer " + adminJwt)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"commissionPercentage\": 2.50, \"notes\": \"Partner tier\"}"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.commissionPercentage").value(2.5));

            // Historical snapshot untouched
            CommissionRecord historical = commissionRecordRepository.findByBookingId(bookingId).orElseThrow();
            assertEquals(new BigDecimal("3.00"), historical.getCommissionPercentage());
            assertEquals(new BigDecimal("30.00"), historical.getCommissionAmount());

            // Next booking uses 2.50% owner override
            BookingDto b2 = bookingService.createBooking(fx.player().getId(), CreateBookingRequest.builder()
                    .turfId(fx.turf().getId())
                    .bookingDate(date.plusDays(1))
                    .startTime(LocalTime.of(10, 0))
                    .endTime(LocalTime.of(11, 0))
                    .paymentMethod(PaymentMethod.FULL_ONLINE)
                    .build(), null);
            assertEquals(0, new BigDecimal("25.00").compareTo(b2.getPlatformCommission()));
            assertEquals(0, new BigDecimal("975.00").compareTo(b2.getOwnerShare()));

            // Clear override -> uses 5.00% global
            mockMvc.perform(delete("/api/admin/owners/" + fx.owner().getId() + "/commission-settings")
                            .header("Authorization", "Bearer " + adminJwt))
                    .andExpect(status().isOk());

            BookingDto b3 = bookingService.createBooking(fx.player().getId(), CreateBookingRequest.builder()
                    .turfId(fx.turf().getId())
                    .bookingDate(date.plusDays(2))
                    .startTime(LocalTime.of(10, 0))
                    .endTime(LocalTime.of(11, 0))
                    .paymentMethod(PaymentMethod.FULL_ONLINE)
                    .build(), null);
            assertEquals(0, new BigDecimal("50.00").compareTo(b3.getPlatformCommission()));
            assertEquals(0, new BigDecimal("950.00").compareTo(b3.getOwnerShare()));

            // 9. Cashfree split-aware refund adjusts PaymentSplit cleanly
            BookingCancellationRequest cancelReq = new BookingCancellationRequest();
            cancelReq.setReason("Weather cancellation");
            cancelReq.setRequestRefund(true);
            cancelReq.setRefundMethod("ORIGINAL_PAYMENT");

            BookingDto cancelled = bookingService.cancelBooking(bookingId, fx.player().getId(), cancelReq);
            assertEquals(BookingStatus.CANCELLED, cancelled.getBookingStatus());
            assertEquals(PaymentStatus.REFUNDED, cancelled.getPaymentStatus());

            List<RefundDto> refunds = refundService.getRefundsByBooking(bookingId, fx.player().getId(), false);
            assertEquals(1, refunds.size());
            assertEquals("CASHFREE", refunds.get(0).getProvider());
            assertEquals(RefundStatus.PROCESSED, refunds.get(0).getStatus());
            assertEquals("REVERSED", refunds.get(0).getSplitReversalStatus());
            assertEquals(SplitStatus.REVERSED,
                    paymentSplitRepository.findFirstByBookingIdOrderByCreatedAtDesc(bookingId).orElseThrow().getSplitStatus());
        } finally {
            commissionCalculationService.clearOwnerCommissionOverride(fx.owner().getId(), fx.admin().getId(), fx.admin().getEmail(), "Cleanup");
            commissionCalculationService.updateGlobalCommission(new BigDecimal("3.00"), null, fx.admin().getId(), fx.admin().getEmail(), "Restore 3%");
        }
    }

    @Test
    void cashfreeWebhookSignatureValidationRetryAndLatePaymentHandling() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        Fixture fx = createFixture(tag);
        String playerJwt = loginJwt(fx.player().getEmail(), "Player@123");
        LocalDate date = timeProvider.today().plusDays(15);

        // 1. Booking 1: Failed payment allows safe retry with fresh Cashfree order, then webhook confirms idempotently
        BookingDto b1 = bookingService.createBooking(fx.player().getId(), CreateBookingRequest.builder()
                .turfId(fx.turf().getId())
                .bookingDate(date)
                .startTime(LocalTime.of(14, 0))
                .endTime(LocalTime.of(15, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        String order1 = b1.getPaymentOrderId();
        UUID booking1Id = UUID.fromString(b1.getBookingId());

        cashfreeApiClient.seedSimulatedPayment(
                order1, "cf_fail_" + tag, "FAILED", new BigDecimal("1000.00"), "INR", "upi", "phonepe", null);
        mockMvc.perform(post("/api/payments/cashfree/verify")
                        .header("Authorization", "Bearer " + playerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"orderId\": \"" + order1 + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.verified").value(false))
                .andExpect(jsonPath("$.data.paymentStatus").value("FAILED"))
                .andExpect(jsonPath("$.data.bookingStatus").value("PENDING"));

        // Retry creates new active Cashfree order ID
        MvcResult retryRes = mockMvc.perform(post("/api/payments/cashfree/create-order")
                        .header("Authorization", "Bearer " + playerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "bookingId", booking1Id.toString(),
                                "transactionType", "BOOKING_PAYMENT"))))
                .andExpect(status().isOk())
                .andReturn();
        String retryOrderId = new JSONObject(retryRes.getResponse().getContentAsString())
                .getJSONObject("data").getString("orderId");
        assertNotEquals(order1, retryOrderId);

        String webhookBody = new JSONObject()
                .put("type", "PAYMENT_SUCCESS_WEBHOOK")
                .put("data", new JSONObject()
                        .put("order", new JSONObject().put("order_id", retryOrderId))
                        .put("payment", new JSONObject()
                                .put("cf_payment_id", "cf_wh_ok_" + tag)
                                .put("payment_amount", 1000.00)
                                .put("payment_currency", "INR")
                                .put("payment_group", "upi")
                                .put("bank_reference", "UTRWH" + tag)))
                .toString();

        String validTs = String.valueOf(Instant.now().getEpochSecond());
        String validSig = CashfreePaymentService.signWebhookPayload(validTs, webhookBody, cashfreeConfig.effectiveWebhookSecret());

        // Missing headers -> 400
        mockMvc.perform(post("/api/payments/cashfree/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(webhookBody))
                .andExpect(status().isBadRequest());

        // Bad signature -> 400
        mockMvc.perform(post("/api/payments/cashfree/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("x-webhook-signature", "tampered_signature")
                        .header("x-webhook-timestamp", validTs)
                        .content(webhookBody))
                .andExpect(status().isBadRequest());

        // Stale timestamp (> 5 min) -> 400
        String staleTs = String.valueOf(Instant.now().getEpochSecond() - 600);
        String staleSig = CashfreePaymentService.signWebhookPayload(staleTs, webhookBody, cashfreeConfig.effectiveWebhookSecret());
        mockMvc.perform(post("/api/payments/cashfree/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("x-webhook-signature", staleSig)
                        .header("x-webhook-timestamp", staleTs)
                        .content(webhookBody))
                .andExpect(status().isBadRequest());

        // Valid webhook -> 200 PROCESSED & booking CONFIRMED
        mockMvc.perform(post("/api/payments/cashfree/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("x-webhook-signature", validSig)
                        .header("x-webhook-timestamp", validTs)
                        .content(webhookBody))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("PROCESSED"));

        Booking confirmed = bookingRepository.findById(booking1Id).orElseThrow();
        assertEquals(BookingStatus.CONFIRMED, confirmed.getBookingStatus());
        assertEquals(PaymentStatus.PAID, confirmed.getPaymentStatus());

        // Replay exact same webhook -> DUPLICATE_IGNORED
        mockMvc.perform(post("/api/payments/cashfree/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("x-webhook-signature", validSig)
                        .header("x-webhook-timestamp", validTs)
                        .content(webhookBody))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("DUPLICATE_IGNORED"));

        assertEquals(1, paymentTransactionRepository
                .findByPaymentOrderIdOrderByCreatedAtDesc(
                        paymentOrderRepository.findByProviderOrderId(retryOrderId).orElseThrow().getId())
                .size());

        // 2. Delayed webhook after reservation expiry logs PaymentException & keeps booking EXPIRED
        BookingDto bLate = bookingService.createBooking(fx.player().getId(), CreateBookingRequest.builder()
                .turfId(fx.turf().getId())
                .bookingDate(date.plusDays(1))
                .startTime(LocalTime.of(16, 0))
                .endTime(LocalTime.of(17, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        Booking lateEntity = bookingRepository.findById(UUID.fromString(bLate.getBookingId())).orElseThrow();
        lateEntity.setReservedUntil(timeProvider.nowDateTime().minusMinutes(3));
        bookingRepository.saveAndFlush(lateEntity);
        assertEquals(1, bookingService.releaseExpiredReservations());

        String latePayId = "cf_wh_late_" + tag;
        String lateBody = new JSONObject()
                .put("type", "PAYMENT_SUCCESS_WEBHOOK")
                .put("data", new JSONObject()
                        .put("order", new JSONObject().put("order_id", bLate.getPaymentOrderId()))
                        .put("payment", new JSONObject()
                                .put("cf_payment_id", latePayId)
                                .put("payment_amount", 1000.00)
                                .put("payment_currency", "INR")
                                .put("payment_group", "upi")))
                .toString();
        String lateTs = String.valueOf(Instant.now().getEpochSecond());
        String lateSig = CashfreePaymentService.signWebhookPayload(lateTs, lateBody, cashfreeConfig.effectiveWebhookSecret());
        mockMvc.perform(post("/api/payments/cashfree/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("x-webhook-signature", lateSig)
                        .header("x-webhook-timestamp", lateTs)
                        .content(lateBody))
                .andExpect(status().isOk());

        assertEquals(BookingStatus.EXPIRED, bookingRepository.findById(lateEntity.getId()).orElseThrow().getBookingStatus());
        assertTrue(paymentExceptionRepository.existsByGatewayPaymentIdAndExceptionType(latePayId, "LATE_PAYMENT_AFTER_EXPIRY"));
        assertTrue(webhookEventRepository.findByEventId("CF:PAYMENT_SUCCESS_WEBHOOK:" + latePayId).isPresent());
    }

    private String loginJwt(String email, String password) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", email,
                                "password", password))))
                .andExpect(status().isOk())
                .andReturn();
        return new JSONObject(res.getResponse().getContentAsString())
                .getJSONObject("data")
                .getString("accessToken");
    }

    private String numericTag(String seed) {
        return String.format("%08d", Math.abs(seed.hashCode() % 100000000));
    }
}
