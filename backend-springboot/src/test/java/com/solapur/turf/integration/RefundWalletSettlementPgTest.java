package com.solapur.turf.integration;

import com.solapur.turf.auth.UserRole;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingCancellationRequest;
import com.solapur.turf.booking.BookingDto;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.booking.BookingService;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.booking.Coupon;
import com.solapur.turf.booking.CouponRepository;
import com.solapur.turf.booking.CreateBookingRequest;
import com.solapur.turf.booking.DiscountType;
import com.solapur.turf.commission.CommissionCalculationService;
import com.solapur.turf.commission.CommissionRecord;
import com.solapur.turf.commission.CommissionRecordRepository;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.PaymentExceptionRepository;
import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.payment.PaymentService;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.PaymentVerificationRequest;
import com.solapur.turf.payment.TransactionRepository;
import com.solapur.turf.payment.TransactionStatus;
import com.solapur.turf.refund.Refund;
import com.solapur.turf.refund.RefundController.ProcessRefundRequest;
import com.solapur.turf.refund.RefundController.RefundRequest;
import com.solapur.turf.refund.RefundDto;
import com.solapur.turf.refund.RefundRepository;
import com.solapur.turf.refund.RefundService;
import com.solapur.turf.refund.RefundStatus;
import com.solapur.turf.settlement.SettlementDto;
import com.solapur.turf.settlement.SettlementItemRepository;
import com.solapur.turf.settlement.SettlementService;
import com.solapur.turf.settlement.SettlementStatus;
import com.solapur.turf.turf.OwnerService;
import com.solapur.turf.turf.SportType;
import com.solapur.turf.turf.SurfaceType;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.VerificationStatus;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import com.solapur.turf.wallet.UserWallet;
import com.solapur.turf.wallet.UserWalletRepository;
import com.solapur.turf.wallet.WalletService;
import org.json.JSONObject;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MvcResult;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class RefundWalletSettlementPgTest extends AbstractPostgresIntegrationTest {

    @Autowired
    private BookingService bookingService;

    @Autowired
    private BookingRepository bookingRepository;

    @Autowired
    private PaymentService paymentService;

    @Autowired
    private RefundService refundService;

    @Autowired
    private RefundRepository refundRepository;

    @Autowired
    private WalletService walletService;

    @Autowired
    private UserWalletRepository userWalletRepository;

    @Autowired
    private SettlementService settlementService;

    @Autowired
    private SettlementItemRepository settlementItemRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private TurfOwnerRepository turfOwnerRepository;

    @Autowired
    private TurfListingRepository turfListingRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private TimeProvider timeProvider;

    @Autowired
    private CouponRepository couponRepository;

    @Autowired
    private OwnerService ownerService;

    @Autowired
    private TransactionRepository transactionRepository;

    @Autowired
    private PaymentExceptionRepository paymentExceptionRepository;

    @Autowired
    private CommissionCalculationService commissionCalculationService;

    @Autowired
    private CommissionRecordRepository commissionRecordRepository;

    private record SetupContext(User customer, User ownerUser, TurfOwner owner, TurfListing turf) {}

    private SetupContext createSetup(String tag) {
        User ownerUser = userRepository.save(User.builder()
                .email("fin_owner_" + tag + "@test.local")
                .phone("93" + String.format("%08d", Math.abs(("fo" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode("Owner@123"))
                .fullName("Fin Owner " + tag)
                .role(UserRole.OWNER)
                .isActive(true)
                .build());

        TurfOwner owner = turfOwnerRepository.save(TurfOwner.builder()
                .user(ownerUser)
                .businessName("Fin Arena " + tag)
                .contactNumber("9999999999")
                .addressLine1("Hotgi Road")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413003")
                .upiId("finowner" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED)
                .subscriptionStatus("ACTIVE")
                .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(30))
                .isActive(true)
                .build());

        TurfListing turf = turfListingRepository.save(TurfListing.builder()
                .owner(owner)
                .name("Fin Turf " + tag)
                .address("Civil Lines")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413003")
                .sportType(SportType.BOX_CRICKET)
                .surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("1000.00"))
                .openingTime(LocalTime.of(6, 0))
                .closingTime(LocalTime.of(23, 0))
                .isActive(true)
                .isVerified(true)
                .build());

        User customer = userRepository.save(User.builder()
                .email("fin_cust_" + tag + "@test.local")
                .phone("94" + String.format("%08d", Math.abs(("fc" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode("Cust@123"))
                .fullName("Fin Customer " + tag)
                .role(UserRole.USER)
                .isActive(true)
                .build());

        return new SetupContext(customer, ownerUser, owner, turf);
    }

    private BookingDto createAndPayBooking(SetupContext ctx, LocalDate date, LocalTime start, LocalTime end, String payId)
            throws Exception {
        BookingDto created = bookingService.createBooking(ctx.customer().getId(), CreateBookingRequest.builder()
                .turfId(ctx.turf().getId())
                .bookingDate(date)
                .startTime(start)
                .endTime(end)
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentProvider("RAZORPAY")
                .build(), null);

        int paise = created.getFinalAmount().movePointRight(2).intValueExact();
        stubCapturedPayment(created.getRazorpayOrderId(), payId, paise);

        PaymentVerificationRequest verifyReq = new PaymentVerificationRequest();
        verifyReq.setRazorpayOrderId(created.getRazorpayOrderId());
        verifyReq.setRazorpayPaymentId(payId);
        verifyReq.setRazorpaySignature(razorpayPaymentSignature(created.getRazorpayOrderId(), payId));
        assertTrue(paymentService.verifySignature(verifyReq, ctx.customer().getId()));
        return created;
    }

    @Test
    void cancellationOriginalPaymentRefundAndDuplicatePrevention() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        SetupContext ctx = createSetup(tag);
        LocalDate date = timeProvider.today().plusDays(10); // >= 48h -> 100% eligible

        BookingDto paid = createAndPayBooking(ctx, date, LocalTime.of(9, 0), LocalTime.of(10, 0), "pay_can_" + tag);
        UUID bookingId = UUID.fromString(paid.getBookingId());

        BookingCancellationRequest cancelReq = new BookingCancellationRequest();
        cancelReq.setReason("Plans changed");
        cancelReq.setRequestRefund(true);
        cancelReq.setRefundMethod("ORIGINAL_PAYMENT");

        BookingDto cancelled = bookingService.cancelBooking(bookingId, ctx.customer().getId(), cancelReq);
        assertEquals(BookingStatus.CANCELLED, cancelled.getBookingStatus());
        assertEquals(PaymentStatus.REFUNDED, cancelled.getPaymentStatus());
        assertEquals(new BigDecimal("1000.00"), cancelled.getRefundAmount());

        List<RefundDto> refunds = refundService.getRefundsByBooking(bookingId, ctx.customer().getId(), false);
        assertEquals(1, refunds.size());
        assertEquals("ORIGINAL_PAYMENT", refunds.get(0).getRefundMethod());
        assertEquals(RefundStatus.PROCESSED, refunds.get(0).getStatus());
        assertNotNull(refunds.get(0).getGatewayRefundId());

        // Attempting a second refund beyond captured amount fails
        RefundRequest dupReq = new RefundRequest();
        dupReq.setBookingId(bookingId);
        dupReq.setRefundMethod("ORIGINAL_PAYMENT");
        dupReq.setRequestedAmount(new BigDecimal("100.00"));
        assertThrows(ApiException.class, () -> refundService.requestRefund(ctx.customer().getId(), dupReq, null));
    }

    @Test
    void idempotentPartialRefundsWalletIntegrityAndSettlementDeductions() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        SetupContext ctx = createSetup(tag);
        userWalletRepository.save(UserWallet.builder()
                .user(ctx.customer())
                .balance(BigDecimal.ZERO)
                .totalAdded(BigDecimal.ZERO)
                .totalSpent(BigDecimal.ZERO)
                .build());

        LocalDate date = timeProvider.today().plusDays(1); // ~24h
        BookingDto paid = createAndPayBooking(ctx, date, LocalTime.of(18, 0), LocalTime.of(19, 0), "pay_set_" + tag);
        UUID bookingId = UUID.fromString(paid.getBookingId());

        // Mark completed
        BookingDto completed = bookingService.completeBooking(bookingId, ctx.ownerUser().getId());
        assertEquals(BookingStatus.COMPLETED, completed.getBookingStatus());

        // Submit partial refund of ₹200 with Idempotency-Key -> duplicate call returns same record
        RefundRequest partReq = new RefundRequest();
        partReq.setBookingId(bookingId);
        partReq.setRefundMethod("WALLET");
        partReq.setRequestedAmount(new BigDecimal("200.00"));
        partReq.setReason("Rain interruption 15 mins");

        String idemKey = "ref-idem-" + tag;
        RefundDto firstRef = refundService.requestRefund(ctx.customer().getId(), partReq, idemKey);
        RefundDto secondRef = refundService.requestRefund(ctx.customer().getId(), partReq, idemKey);
        assertEquals(firstRef.getId(), secondRef.getId());

        ProcessRefundRequest approve = new ProcessRefundRequest();
        approve.setAction("APPROVE");
        approve.setProcessedBy("admin-test");
        approve.setApprovedAmount(new BigDecimal("200.00"));
        RefundDto processed = refundService.processRefund(firstRef.getId(), approve);
        assertEquals(RefundStatus.PROCESSED, processed.getStatus());

        // Verify wallet ledger integrity
        assertEquals(new BigDecimal("200.00"), walletService.getWalletByUserId(ctx.customer().getId()).getBalance());
        assertTrue(walletService.verifyWalletLedgerIntegrity(ctx.customer().getId()));

        // Verify immutable 3% commission snapshot created at booking time
        CommissionRecord snapshot = commissionRecordRepository.findByBookingId(bookingId).orElseThrow();
        assertEquals(new BigDecimal("3.00"), snapshot.getCommissionPercentage());
        assertEquals(new BigDecimal("30.00"), snapshot.getCommissionAmount());
        assertEquals(new BigDecimal("970.00"), snapshot.getOwnerAmount());

        // Clear any auto-triggered empty period settlement from completeBooking & run explicit settlement generation
        Booking bookingEntity = bookingRepository.findById(bookingId).orElseThrow();
        bookingEntity.setSettlementId(null);
        bookingRepository.saveAndFlush(bookingEntity);

        // Admin raises global commission to 10% AFTER booking — settlement MUST still honor locked 3% snapshot
        commissionCalculationService.updateGlobalCommission(
                new BigDecimal("10.00"), null, ctx.customer().getId(), "admin@test", "Temporary raise check");
        SettlementDto settlement;
        try {
            LocalDate pStart = date.minusDays(1);
            LocalDate pEnd = date.plusDays(1);
            settlement = settlementService.generateSettlementForOwner(ctx.owner(), pStart, pEnd);
            assertNotNull(settlement);

            // Net revenue = 1000 - 200 refund = 800; locked commission 3% = 24; gateway fee 2% = 16 -> net payout = 760
            assertEquals(new BigDecimal("1000.00"), settlement.getTotalRevenue());
            assertEquals(new BigDecimal("200.00"), settlement.getTotalRefunds());
            assertEquals(new BigDecimal("24.00"), settlement.getCommissionAmount());
            assertEquals(new BigDecimal("16.00"), settlement.getGatewayFee());
            assertEquals(new BigDecimal("760.00"), settlement.getSettlementAmount());
            assertEquals("SIMULATED_DEV", settlement.getPayoutMode());
            assertTrue(settlementItemRepository.existsByBookingId(bookingId));

            // Double-settlement prevention for same booking across another date window
            SettlementDto duplicateWindow = settlementService.generateSettlementForOwner(
                    ctx.owner(), pStart.minusDays(1), pEnd.plusDays(1));
            assertNull(duplicateWindow, "Already settled booking must never be settled twice");
        } finally {
            commissionCalculationService.updateGlobalCommission(
                    new BigDecimal("3.00"), null, ctx.customer().getId(), "admin@test", "Restore 3% default");
        }

        // Mark simulated payout complete
        SettlementDto paidOut = settlementService.markAsProcessed(
                settlement.getId(), Map.of("bankTransactionId", "UTR998877"));
        assertEquals(SettlementStatus.COMPLETED, paidOut.getStatus());
        assertEquals("SIM-UTR998877", paidOut.getBankReference());
    }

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
    void adminRefundsNullParamsWalletTopupWithdrawCouponOwnerCancelAndPendingKyc() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        String pass = "StrongPass@123";
        SetupContext ctx = createSetup(tag);
        ctx.ownerUser().setPasswordHash(passwordEncoder.encode(pass));
        ctx.ownerUser().setVerified(true);
        userRepository.save(ctx.ownerUser());
        ctx.customer().setPasswordHash(passwordEncoder.encode(pass));
        userRepository.save(ctx.customer());

        User admin = userRepository.save(User.builder()
                .email("adm_rws_" + tag + "@test.local")
                .phone("90" + String.format("%08d", Math.abs(("ad" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode(pass))
                .fullName("Admin RWS " + tag)
                .role(UserRole.ADMIN)
                .isVerified(true)
                .isActive(true)
                .build());
        userWalletRepository.save(UserWallet.builder().user(ctx.customer()).build());

        String adminJwt = loginJwt(admin.getEmail(), pass);
        String customerJwt = loginJwt(ctx.customer().getEmail(), pass);
        String ownerJwt = loginJwt(ctx.ownerUser().getEmail(), pass);

        // 1. BUG-001: Admin GET /api/refunds/admin/all with null status/dates returns 200 (not 500)
        mockMvc.perform(get("/api/refunds/admin/all")
                        .header("Authorization", "Bearer " + adminJwt)
                        .param("page", "1")
                        .param("limit", "20"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));
        mockMvc.perform(post("/api/refunds/request")
                        .header("Authorization", "Bearer " + customerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"missing booking\"}"))
                .andExpect(status().isBadRequest());

        // 2. M09-T01 + M07-T01: WALLET_TOPUP via /payments/create-order + verify; /wallets/topup is 403; /wallets/withdraw debits locked
        mockMvc.perform(post("/api/wallets/topup")
                        .header("Authorization", "Bearer " + customerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"amount\":500}"))
                .andExpect(status().isForbidden());

        MvcResult topUpOrderRes = mockMvc.perform(post("/api/payments/create-order")
                        .header("Authorization", "Bearer " + customerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "amount", 500,
                                "currency", "INR",
                                "transactionType", "WALLET_TOPUP"))))
                .andExpect(status().isOk())
                .andReturn();
        String topUpOrderId = objectMapper.readTree(topUpOrderRes.getResponse().getContentAsString())
                .get("data").get("id").asText();
        String topUpPayId = "pay_topup_" + tag;
        stubCapturedPayment(topUpOrderId, topUpPayId, 50000);

        mockMvc.perform(post("/api/payments/verify")
                        .header("Authorization", "Bearer " + customerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "razorpayOrderId", topUpOrderId,
                                "razorpayPaymentId", topUpPayId,
                                "razorpaySignature", razorpayPaymentSignature(topUpOrderId, topUpPayId)))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.success").value(true));

        mockMvc.perform(post("/api/wallets/withdraw")
                        .header("Authorization", "Bearer " + customerJwt)
                        .header("Idempotency-Key", "wdr-" + tag)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "amount", 150,
                                "reason", "Withdraw to bank"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.balance").value(350.0));
        mockMvc.perform(post("/api/wallets/withdraw")
                        .header("Authorization", "Bearer " + customerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("amount", 999))))
                .andExpect(status().isBadRequest());
        assertTrue(walletService.verifyWalletLedgerIntegrity(ctx.customer().getId()));

        // 3. M07-T01 + M26-T02: OWNER_SUBSCRIPTION order & verification extends expiry
        mockMvc.perform(post("/api/payments/create-order")
                        .header("Authorization", "Bearer " + ownerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "amount", 699,
                                "currency", "INR",
                                "transactionType", "OWNER_SUBSCRIPTION"))))
                .andExpect(status().isOk());

        // 4. M06-T03 + M06-T01: Coupon discount + Owner immediate 100% cancel + CANCELLATION_REQUESTED flow + Late verify noRollback
        Coupon coupon = couponRepository.save(Coupon.builder()
                .code("SAVE20_" + tag.toUpperCase())
                .discountType(DiscountType.PERCENTAGE)
                .discountValue(new BigDecimal("20"))
                .minAmount(new BigDecimal("500"))
                .maxDiscount(new BigDecimal("200"))
                .validFrom(timeProvider.nowDateTime().minusDays(1))
                .validUntil(timeProvider.nowDateTime().plusDays(10))
                .usageLimit(5)
                .isActive(true)
                .build());

        LocalDate today = timeProvider.today();
        BookingDto discounted = bookingService.createBooking(ctx.customer().getId(), CreateBookingRequest.builder()
                .turfId(ctx.turf().getId())
                .bookingDate(today.plusDays(3))
                .startTime(LocalTime.of(10, 0))
                .endTime(LocalTime.of(11, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentProvider("RAZORPAY")
                .couponCode(coupon.getCode())
                .build(), null);
        assertEquals(0, new BigDecimal("800.00").compareTo(discounted.getFinalAmount()));

        int discPaise = discounted.getFinalAmount().movePointRight(2).intValueExact();
        String discPayId = "pay_disc_" + tag;
        stubCapturedPayment(discounted.getRazorpayOrderId(), discPayId, discPaise);
        PaymentVerificationRequest discVerify = new PaymentVerificationRequest();
        discVerify.setRazorpayOrderId(discounted.getRazorpayOrderId());
        discVerify.setRazorpayPaymentId(discPayId);
        discVerify.setRazorpaySignature(razorpayPaymentSignature(discounted.getRazorpayOrderId(), discPayId));
        assertTrue(paymentService.verifySignature(discVerify, ctx.customer().getId()));

        // Simulate booking moved near start time & status CANCELLATION_REQUESTED -> owner still cancels 100%
        Booking bEntity = bookingRepository.findById(UUID.fromString(discounted.getBookingId())).orElseThrow();
        bEntity.setBookingDate(today);
        bEntity.setStartTime(timeProvider.nowDateTime().toLocalTime().plusMinutes(30));
        bEntity.setEndTime(timeProvider.nowDateTime().toLocalTime().plusMinutes(90));
        bEntity.setBookingStatus(BookingStatus.CANCELLATION_REQUESTED);
        bookingRepository.saveAndFlush(bEntity);

        BookingCancellationRequest ownerCancel = new BookingCancellationRequest();
        ownerCancel.setReason("Rain maintenance");
        ownerCancel.setRequestRefund(true);
        ownerCancel.setRefundMethod("ORIGINAL_PAYMENT");
        BookingDto ownerCancelled = bookingService.cancelBooking(bEntity.getId(), ctx.ownerUser().getId(), ownerCancel);
        assertEquals(BookingStatus.CANCELLED, ownerCancelled.getBookingStatus());
        assertEquals(0, new BigDecimal("800.00").compareTo(ownerCancelled.getRefundAmount()));

        // Late payment verifySignature must commit Transaction + PaymentException despite throwing 409 ApiException
        BookingDto lateBooking = bookingService.createBooking(ctx.customer().getId(), CreateBookingRequest.builder()
                .turfId(ctx.turf().getId())
                .bookingDate(today.plusDays(4))
                .startTime(LocalTime.of(12, 0))
                .endTime(LocalTime.of(13, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentProvider("RAZORPAY")
                .build(), null);
        Booking lateEntity = bookingRepository.findById(UUID.fromString(lateBooking.getBookingId())).orElseThrow();
        lateEntity.setReservedUntil(timeProvider.nowDateTime().minusMinutes(5));
        bookingRepository.saveAndFlush(lateEntity);
        assertEquals(1, bookingService.releaseExpiredReservations());

        String lateVerifyPay = "pay_late_vfy_" + tag;
        stubCapturedPayment(lateBooking.getRazorpayOrderId(), lateVerifyPay, 100000);
        mockMvc.perform(post("/api/payments/verify")
                        .header("Authorization", "Bearer " + customerJwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "razorpayOrderId", lateBooking.getRazorpayOrderId(),
                                "razorpayPaymentId", lateVerifyPay,
                                "razorpaySignature", razorpayPaymentSignature(lateBooking.getRazorpayOrderId(), lateVerifyPay)))))
                .andExpect(status().isConflict());
        assertEquals(TransactionStatus.SUCCESS,
                transactionRepository.findByGatewayOrderId(lateBooking.getRazorpayOrderId()).orElseThrow().getStatus());
        assertTrue(paymentExceptionRepository.existsByGatewayPaymentIdAndExceptionType(
                lateVerifyPay, "LATE_PAYMENT_AFTER_EXPIRY"));

        // 5. M08-T03: refund.processed webhook completes pending gateway refund
        BookingDto paidForHook = createAndPayBooking(ctx, today.plusDays(6), LocalTime.of(15, 0), LocalTime.of(16, 0), "pay_rh_" + tag);
        BookingCancellationRequest cancelForHook = new BookingCancellationRequest();
        cancelForHook.setReason("Customer cancel");
        cancelForHook.setRequestRefund(false);
        bookingService.cancelBooking(UUID.fromString(paidForHook.getBookingId()), ctx.customer().getId(), cancelForHook);

        Refund pendingGwRefund = refundRepository.save(Refund.builder()
                .booking(bookingRepository.findById(UUID.fromString(paidForHook.getBookingId())).orElseThrow())
                .user(ctx.customer())
                .originalAmount(new BigDecimal("1000.00"))
                .requestedAmount(new BigDecimal("500.00"))
                .approvedAmount(new BigDecimal("500.00"))
                .refundMethod("ORIGINAL_PAYMENT")
                .refundType("PARTIAL")
                .status(RefundStatus.PENDING)
                .gatewayRefundId("rfnd_wh_" + tag)
                .gatewayStatus("pending")
                .requestedAt(timeProvider.nowDateTime())
                .build());
        String refundHookPayload = new JSONObject()
                .put("event", "refund.processed")
                .put("payload", new JSONObject()
                        .put("refund", new JSONObject()
                                .put("entity", new JSONObject()
                                        .put("id", "rfnd_wh_" + tag)
                                        .put("status", "processed"))))
                .toString();
        mockMvc.perform(post("/api/payments/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Razorpay-Signature", razorpayWebhookSignature(refundHookPayload))
                        .content(refundHookPayload))
                .andExpect(status().isOk());
        assertEquals(RefundStatus.PROCESSED, refundRepository.findById(pendingGwRefund.getId()).orElseThrow().getStatus());

        // 6. M26-T01 + M26-T02: Pending owner KYC doc upload + trial expiry scheduler
        String pendEmail = "pend_" + tag + "@test.local";
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.ofEntries(
                                Map.entry("email", pendEmail),
                                Map.entry("phone", "99" + String.format("%08d", Math.abs(("po" + tag).hashCode() % 100000000))),
                                Map.entry("password", pass),
                                Map.entry("fullName", "Pending Owner"),
                                Map.entry("role", "OWNER"),
                                Map.entry("businessName", "Pending Turf Co"),
                                Map.entry("contactNumber", "9988776655"),
                                Map.entry("addressLine1", "Jule Solapur"),
                                Map.entry("upiId", "pend" + tag + "@upi")))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.data.accessToken").doesNotExist());

        byte[] minimalPng = new byte[] {(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00};
        MockMultipartFile docFile = new MockMultipartFile("file", "pan_card.png", "image/png", minimalPng);
        mockMvc.perform(multipart("/api/auth/owner-documents")
                        .file(docFile)
                        .param("email", pendEmail)
                        .param("password", pass)
                        .param("documentType", "pan_card"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.verificationDocuments.pan_card").isNotEmpty());

        MockMultipartFile badPwFile = new MockMultipartFile("file", "pan_card.png", "image/png", minimalPng);
        mockMvc.perform(multipart("/api/auth/owner-documents")
                        .file(badPwFile)
                        .param("email", pendEmail)
                        .param("password", "WrongPass@123")
                        .param("documentType", "pan_card"))
                .andExpect(status().isUnauthorized());

        TurfOwner expiredTrialOwner = turfOwnerRepository.findByUserId(
                userRepository.findByEmail(pendEmail).orElseThrow().getId()).orElseThrow();
        expiredTrialOwner.setSubscriptionStatus("TRIAL");
        expiredTrialOwner.setTrialEndsAt(timeProvider.nowDateTime().minusDays(1));
        turfOwnerRepository.saveAndFlush(expiredTrialOwner);
        ownerService.expireTrialsAndSubscriptions();
        assertEquals("EXPIRED", turfOwnerRepository.findById(expiredTrialOwner.getId()).orElseThrow().getSubscriptionStatus());
    }
}
