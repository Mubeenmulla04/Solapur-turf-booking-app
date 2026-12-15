package com.solapur.turf.integration;

import com.solapur.turf.auth.UserRole;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingCancellationRequest;
import com.solapur.turf.booking.BookingDto;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.booking.BookingService;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.booking.CreateBookingRequest;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.payment.PaymentService;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.PaymentVerificationRequest;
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
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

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

        // Clear any auto-triggered empty period settlement from completeBooking & run explicit settlement generation
        Booking bookingEntity = bookingRepository.findById(bookingId).orElseThrow();
        bookingEntity.setSettlementId(null);
        bookingRepository.saveAndFlush(bookingEntity);

        LocalDate pStart = date.minusDays(1);
        LocalDate pEnd = date.plusDays(1);
        SettlementDto settlement = settlementService.generateSettlementForOwner(ctx.owner(), pStart, pEnd);
        assertNotNull(settlement);

        // Net revenue = 1000 - 200 refund = 800; commission 10% = 80; gateway fee 2% = 16 -> net payout = 704
        assertEquals(new BigDecimal("1000.00"), settlement.getTotalRevenue());
        assertEquals(new BigDecimal("200.00"), settlement.getTotalRefunds());
        assertEquals(new BigDecimal("80.00"), settlement.getCommissionAmount());
        assertEquals(new BigDecimal("16.00"), settlement.getGatewayFee());
        assertEquals(new BigDecimal("704.00"), settlement.getSettlementAmount());
        assertEquals("SIMULATED_DEV", settlement.getPayoutMode());
        assertTrue(settlementItemRepository.existsByBookingId(bookingId));

        // Double-settlement prevention for same booking across another date window
        SettlementDto duplicateWindow = settlementService.generateSettlementForOwner(
                ctx.owner(), pStart.minusDays(1), pEnd.plusDays(1));
        assertNull(duplicateWindow, "Already settled booking must never be settled twice");

        // Mark simulated payout complete
        SettlementDto paidOut = settlementService.markAsProcessed(
                settlement.getId(), Map.of("bankTransactionId", "UTR998877"));
        assertEquals(SettlementStatus.COMPLETED, paidOut.getStatus());
        assertEquals("SIM-UTR998877", paidOut.getBankReference());
    }
}
