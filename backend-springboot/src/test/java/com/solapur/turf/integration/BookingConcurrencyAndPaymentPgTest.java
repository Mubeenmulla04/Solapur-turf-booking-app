package com.solapur.turf.integration;

import com.solapur.turf.auth.UserRole;
import com.solapur.turf.booking.Booking;
import com.solapur.turf.booking.BookingDto;
import com.solapur.turf.booking.BookingRepository;
import com.solapur.turf.booking.BookingRescheduleRequest;
import com.solapur.turf.booking.BookingService;
import com.solapur.turf.booking.BookingStatus;
import com.solapur.turf.booking.CreateBookingRequest;
import com.solapur.turf.common.BookingAlreadyExistsException;
import com.solapur.turf.common.InvalidRequestException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.payment.PaymentException;
import com.solapur.turf.payment.PaymentExceptionRepository;
import com.solapur.turf.payment.PaymentFailureRequest;
import com.solapur.turf.payment.PaymentMethod;
import com.solapur.turf.payment.PaymentOrderRequest;
import com.solapur.turf.payment.PaymentService;
import com.solapur.turf.payment.PaymentStatus;
import com.solapur.turf.payment.PaymentVerificationRequest;
import com.solapur.turf.payment.WebhookEventRepository;
import com.solapur.turf.turf.AvailabilitySlot;
import com.solapur.turf.turf.AvailabilitySlotRepository;
import com.solapur.turf.turf.DynamicPricingRule;
import com.solapur.turf.turf.DynamicPricingRuleRepository;
import com.solapur.turf.turf.SlotStatus;
import com.solapur.turf.turf.SportType;
import com.solapur.turf.turf.SurfaceType;
import com.solapur.turf.turf.TurfListing;
import com.solapur.turf.turf.TurfListingRepository;
import com.solapur.turf.turf.TurfOwner;
import com.solapur.turf.turf.TurfOwnerRepository;
import com.solapur.turf.turf.VerificationStatus;
import com.solapur.turf.user.User;
import com.solapur.turf.user.UserRepository;
import org.json.JSONObject;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MvcResult;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class BookingConcurrencyAndPaymentPgTest extends AbstractPostgresIntegrationTest {

    @Autowired
    private BookingService bookingService;

    @Autowired
    private BookingRepository bookingRepository;

    @Autowired
    private PaymentService paymentService;

    @Autowired
    private PaymentExceptionRepository paymentExceptionRepository;

    @Autowired
    private WebhookEventRepository webhookEventRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private TurfOwnerRepository turfOwnerRepository;

    @Autowired
    private TurfListingRepository turfListingRepository;

    @Autowired
    private AvailabilitySlotRepository availabilitySlotRepository;

    @Autowired
    private DynamicPricingRuleRepository dynamicPricingRuleRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private TimeProvider timeProvider;

    private TurfListing createTestTurf(String tag) {
        User ownerUser = userRepository.save(User.builder()
                .email("owner_" + tag + "@test.local")
                .phone("91" + String.format("%08d", Math.abs(("o" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode("Owner@123"))
                .fullName("Owner " + tag)
                .role(UserRole.OWNER)
                .isActive(true)
                .build());

        TurfOwner owner = turfOwnerRepository.save(TurfOwner.builder()
                .user(ownerUser)
                .businessName("Arena " + tag)
                .contactNumber("9999999999")
                .addressLine1("Hotgi Road")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413003")
                .upiId("owner" + tag + "@upi")
                .verificationStatus(VerificationStatus.APPROVED)
                .subscriptionStatus("ACTIVE")
                .subscriptionExpiresAt(timeProvider.nowDateTime().plusDays(30))
                .isActive(true)
                .build());

        return turfListingRepository.save(TurfListing.builder()
                .owner(owner)
                .name("Solapur Turf " + tag)
                .address("Ring Road")
                .city("Solapur")
                .state("Maharashtra")
                .pinCode("413003")
                .sportType(SportType.FOOTBALL)
                .surfaceType(SurfaceType.ARTIFICIAL_GRASS)
                .hourlyRate(new BigDecimal("1000.00"))
                .openingTime(LocalTime.of(6, 0))
                .closingTime(LocalTime.of(23, 0))
                .isActive(true)
                .isVerified(true)
                .build());
    }

    private User createCustomer(String tag) {
        return userRepository.save(User.builder()
                .email("cust_" + tag + "@test.local")
                .phone("92" + String.format("%08d", Math.abs(("c" + tag).hashCode() % 100000000)))
                .passwordHash(passwordEncoder.encode("Cust@123"))
                .fullName("Customer " + tag)
                .role(UserRole.USER)
                .isActive(true)
                .build());
    }

    @Test
    void hundredConcurrentRequestsForSameSlotAllowOnlyOneBooking() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        TurfListing turf = createTestTurf(tag);
        LocalDate date = timeProvider.today().plusDays(5);

        int threads = 100;
        List<User> users = new ArrayList<>(threads);
        for (int i = 0; i < threads; i++) {
            users.add(createCustomer(tag + "_" + i));
        }

        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch ready = new CountDownLatch(threads);
        CountDownLatch go = new CountDownLatch(1);
        AtomicInteger successCount = new AtomicInteger(0);
        AtomicInteger rejectedCount = new AtomicInteger(0);

        List<Future<?>> futures = new ArrayList<>(threads);
        for (int i = 0; i < threads; i++) {
            final UUID uid = users.get(i).getId();
            futures.add(pool.submit((Callable<Void>) () -> {
                ready.countDown();
                go.await();
                try {
                    bookingService.createBooking(uid, CreateBookingRequest.builder()
                            .turfId(turf.getId())
                            .bookingDate(date)
                            .startTime(LocalTime.of(10, 0))
                            .endTime(LocalTime.of(11, 0))
                            .paymentMethod(PaymentMethod.FULL_ONLINE)
                            .build(), null);
                    successCount.incrementAndGet();
                } catch (BookingAlreadyExistsException ex) {
                    rejectedCount.incrementAndGet();
                }
                return null;
            }));
        }

        assertTrue(ready.await(15, java.util.concurrent.TimeUnit.SECONDS));
        go.countDown();
        for (Future<?> f : futures) {
            f.get();
        }
        pool.shutdown();

        assertEquals(1, successCount.get(), "Exactly 1 concurrent booking request must succeed");
        assertEquals(99, rejectedCount.get(), "Remaining 99 requests must fail with BookingAlreadyExistsException");
        assertEquals(1, bookingRepository.findActiveByTurfIdAndDate(turf.getId(), date).size());
    }

    @Test
    void overlappingSlotsBlockedSlotsAndOnlineOnlyEnforcement() {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        TurfListing turf = createTestTurf(tag);
        User customer1 = createCustomer(tag + "_1");
        User customer2 = createCustomer(tag + "_2");
        LocalDate date = timeProvider.today().plusDays(6);

        // Legacy payment methods rejected for new bookings
        for (PaymentMethod legacy : List.of(PaymentMethod.CASH, PaymentMethod.PARTIAL_ONLINE_CASH,
                PaymentMethod.CASH_ON_BOOKING, PaymentMethod.WALLET)) {
            assertThrows(InvalidRequestException.class, () -> bookingService.createBooking(
                    customer1.getId(),
                    CreateBookingRequest.builder()
                            .turfId(turf.getId())
                            .bookingDate(date)
                            .startTime(LocalTime.of(8, 0))
                            .endTime(LocalTime.of(9, 0))
                            .paymentMethod(legacy)
                            .build(), null));
        }

        // Book 10:00 - 12:00
        BookingDto first = bookingService.createBooking(customer1.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(10, 0))
                .endTime(LocalTime.of(12, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), "idem-" + tag);
        assertEquals(new BigDecimal("2000.00"), first.getFinalAmount());

        // Idempotent retry returns same booking
        BookingDto idemRetry = bookingService.createBooking(customer1.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(10, 0))
                .endTime(LocalTime.of(12, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), "idem-" + tag);
        assertEquals(first.getBookingId(), idemRetry.getBookingId());

        // Overlapping ranges: 09:00-11:00, 11:00-13:00, 10:30-11:30 must fail
        for (LocalTime[] window : List.of(
                new LocalTime[]{LocalTime.of(9, 0), LocalTime.of(11, 0)},
                new LocalTime[]{LocalTime.of(11, 0), LocalTime.of(13, 0)},
                new LocalTime[]{LocalTime.of(10, 30), LocalTime.of(11, 30)})) {
            assertThrows(BookingAlreadyExistsException.class, () -> bookingService.createBooking(
                    customer2.getId(),
                    CreateBookingRequest.builder()
                            .turfId(turf.getId())
                            .bookingDate(date)
                            .startTime(window[0])
                            .endTime(window[1])
                            .paymentMethod(PaymentMethod.FULL_ONLINE)
                            .build(), null));
        }

        // Owner maintenance/blocked slot prevents booking
        availabilitySlotRepository.save(AvailabilitySlot.builder()
                .turf(turf)
                .date(date)
                .startTime(LocalTime.of(16, 0))
                .endTime(LocalTime.of(17, 0))
                .status(SlotStatus.MAINTENANCE)
                .price(new BigDecimal("1000.00"))
                .build());

        assertThrows(BookingAlreadyExistsException.class, () -> bookingService.createBooking(
                customer2.getId(),
                CreateBookingRequest.builder()
                        .turfId(turf.getId())
                        .bookingDate(date)
                        .startTime(LocalTime.of(16, 0))
                        .endTime(LocalTime.of(17, 0))
                        .paymentMethod(PaymentMethod.FULL_ONLINE)
                        .build(), null));
    }

    @Test
    void expiredReservationReleaseAllowsRebookingAndLatePaymentLogsException() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        TurfListing turf = createTestTurf(tag);
        User c1 = createCustomer(tag + "_a");
        User c2 = createCustomer(tag + "_b");
        LocalDate date = timeProvider.today().plusDays(7);

        BookingDto first = bookingService.createBooking(c1.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(14, 0))
                .endTime(LocalTime.of(15, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentProvider("RAZORPAY")
                .build(), null);

        // Simulate 11 minutes passing by moving reservedUntil into the past
        UUID firstBookingId = UUID.fromString(first.getBookingId());
        Booking stored = bookingRepository.findById(firstBookingId).orElseThrow();
        stored.setReservedUntil(timeProvider.nowDateTime().minusMinutes(2));
        bookingRepository.saveAndFlush(stored);

        int released = bookingService.releaseExpiredReservations();
        assertTrue(released >= 1);

        Booking afterExpiry = bookingRepository.findById(firstBookingId).orElseThrow();
        assertEquals(BookingStatus.EXPIRED, afterExpiry.getBookingStatus());
        assertNotNull(afterExpiry.getExpiredAt());

        // Slot is now free for another customer
        BookingDto rebooked = bookingService.createBooking(c2.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(14, 0))
                .endTime(LocalTime.of(15, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        assertEquals(BookingStatus.PENDING, rebooked.getBookingStatus());

        // Late webhook capture arrives for the expired booking's Razorpay order
        String latePayId = "pay_late_" + tag;
        JSONObject webhookBody = new JSONObject()
                .put("event", "payment.captured")
                .put("payload", new JSONObject()
                        .put("payment", new JSONObject()
                                .put("entity", new JSONObject()
                                        .put("id", latePayId)
                                        .put("order_id", first.getRazorpayOrderId())
                                        .put("status", "captured")
                                        .put("currency", "INR")
                                        .put("amount", 100000))));
        String rawPayload = webhookBody.toString();
        String sig = razorpayWebhookSignature(rawPayload);

        mockMvc.perform(post("/api/payments/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Razorpay-Signature", sig)
                        .header("X-Razorpay-Event-Id", "evt_late_" + tag)
                        .content(rawPayload))
                .andExpect(status().isOk());

        // Expired booking remains EXPIRED so rebooked slot isn't double-booked, and PaymentException is created
        assertEquals(BookingStatus.EXPIRED, bookingRepository.findById(firstBookingId).orElseThrow().getBookingStatus());
        List<PaymentException> exceptions = paymentExceptionRepository.findByStatusOrderByCreatedAtDesc("OPEN");
        assertTrue(exceptions.stream().anyMatch(e -> latePayId.equals(e.getGatewayPaymentId())
                && "LATE_PAYMENT_AFTER_EXPIRY".equals(e.getExceptionType())));
    }

    @Test
    void paymentFailureRetryVerifyAndDuplicateWebhookIdempotency() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        TurfListing turf = createTestTurf(tag);
        User customer = createCustomer(tag);
        LocalDate date = timeProvider.today().plusDays(8);

        BookingDto created = bookingService.createBooking(customer.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(17, 0))
                .endTime(LocalTime.of(18, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentProvider("RAZORPAY")
                .build(), null);
        UUID bookingId = UUID.fromString(created.getBookingId());

        // 1. Failure marks PENDING booking payment as FAILED without releasing reservation prematurely
        PaymentFailureRequest failureReq = new PaymentFailureRequest();
        failureReq.setRazorpayOrderId(created.getRazorpayOrderId());
        failureReq.setErrorCode("BAD_REQUEST_ERROR");
        failureReq.setErrorDescription("Customer cancelled checkout");
        paymentService.handlePaymentFailure(failureReq, customer.getId());
        assertEquals(PaymentStatus.FAILED, bookingRepository.findById(bookingId).orElseThrow().getPaymentStatus());
        assertEquals(BookingStatus.PENDING, bookingRepository.findById(bookingId).orElseThrow().getBookingStatus());

        // 2. Retry payment creates new valid order for the reserved booking
        var retryOrder = paymentService.createOrder(PaymentOrderRequest.builder()
                .bookingId(bookingId)
                .amount(created.getFinalAmount())
                .currency("INR")
                .transactionType("BOOKING_PAYMENT")
                .build(), customer.getId());
        assertNotEquals(created.getRazorpayOrderId(), retryOrder.getId());

        // 3. Verify signature confirms booking + sets PaymentStatus.PAID
        String payId = "pay_ok_" + tag;
        stubCapturedPayment(retryOrder.getId(), payId, 100000);
        PaymentVerificationRequest verifyReq = new PaymentVerificationRequest();
        verifyReq.setRazorpayOrderId(retryOrder.getId());
        verifyReq.setRazorpayPaymentId(payId);
        verifyReq.setRazorpaySignature(razorpayPaymentSignature(retryOrder.getId(), payId));
        assertTrue(paymentService.verifySignature(verifyReq, customer.getId()));

        Booking confirmed = bookingRepository.findById(bookingId).orElseThrow();
        assertEquals(BookingStatus.CONFIRMED, confirmed.getBookingStatus());
        assertEquals(PaymentStatus.PAID, confirmed.getPaymentStatus());
        assertNull(confirmed.getReservedUntil());

        // 4. Duplicate webhook callback with invalid signature rejected (400), valid signature is idempotent
        JSONObject webhookBody = new JSONObject()
                .put("event", "payment.captured")
                .put("payload", new JSONObject()
                        .put("payment", new JSONObject()
                                .put("entity", new JSONObject()
                                        .put("id", payId)
                                        .put("order_id", retryOrder.getId())
                                        .put("status", "captured")
                                        .put("currency", "INR")
                                        .put("amount", 100000))));
        String rawPayload = webhookBody.toString();
        String validSig = razorpayWebhookSignature(rawPayload);
        String eventId = "evt_dup_" + tag;

        mockMvc.perform(post("/api/payments/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Razorpay-Signature", "invalid_sig")
                        .content(rawPayload))
                .andExpect(status().isBadRequest());

        mockMvc.perform(post("/api/payments/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Razorpay-Signature", validSig)
                        .header("X-Razorpay-Event-Id", eventId)
                        .content(rawPayload))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/payments/webhook")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Razorpay-Signature", validSig)
                        .header("X-Razorpay-Event-Id", eventId)
                        .content(rawPayload))
                .andExpect(status().isOk());

        assertTrue(webhookEventRepository.findByEventId(eventId).isPresent());
    }

    @Test
    void customerRescheduleSlotAndHigherPriceRejectionPgTest() throws Exception {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        TurfListing turf = createTestTurf(tag);
        User c1 = createCustomer(tag + "_r1");
        User c2 = createCustomer(tag + "_r2");
        LocalDate date = timeProvider.today().plusDays(9);

        // Peak evening pricing multiplier 18:00-21:00 so evening slots cost ₹1500 vs ₹1000 morning
        dynamicPricingRuleRepository.save(DynamicPricingRule.builder()
                .turf(turf)
                .startTime(LocalTime.of(18, 0))
                .endTime(LocalTime.of(21, 0))
                .multiplier(new BigDecimal("1.50"))
                .isActive(true)
                .description("Evening Peak")
                .build());

        // C1 books 10:00-11:00 and confirms payment
        BookingDto b1 = bookingService.createBooking(c1.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(10, 0))
                .endTime(LocalTime.of(11, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .paymentProvider("RAZORPAY")
                .build(), null);
        String payId = "pay_resch_" + tag;
        stubCapturedPayment(b1.getRazorpayOrderId(), payId, 100000);
        PaymentVerificationRequest verifyReq = new PaymentVerificationRequest();
        verifyReq.setRazorpayOrderId(b1.getRazorpayOrderId());
        verifyReq.setRazorpayPaymentId(payId);
        verifyReq.setRazorpaySignature(razorpayPaymentSignature(b1.getRazorpayOrderId(), payId));
        assertTrue(paymentService.verifySignature(verifyReq, c1.getId()));

        // C2 occupies 12:00-13:00
        bookingService.createBooking(c2.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(12, 0))
                .endTime(LocalTime.of(13, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);

        // Login C1 for MockMvc PATCH /api/bookings/{id}/reschedule
        MvcResult loginRes = mockMvc.perform(post("/api/auth/login")
                        .with(req -> {
                            req.setRemoteAddr("10.88.1.11");
                            return req;
                        })
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "identifier", c1.getEmail(),
                                "password", "Cust@123"))))
                .andExpect(status().isOk())
                .andReturn();
        String c1Jwt = objectMapper.readTree(loginRes.getResponse().getContentAsString())
                .get("data").get("accessToken").asText();

        UUID bookingId = UUID.fromString(b1.getBookingId());

        // 1. Occupied 12:00-13:00 must reject (400)
        BookingRescheduleRequest overlapReq = new BookingRescheduleRequest();
        overlapReq.setBookingId(bookingId);
        overlapReq.setNewDate(date);
        overlapReq.setNewStartTime(LocalTime.of(12, 0));
        overlapReq.setNewEndTime(LocalTime.of(13, 0));
        overlapReq.setReason("Move to noon");
        mockMvc.perform(patch("/api/bookings/" + bookingId + "/reschedule")
                        .header("Authorization", "Bearer " + c1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(overlapReq)))
                .andExpect(status().isBadRequest());

        // 2. Higher-priced peak 18:00-19:00 on already PAID booking rejects (400)
        BookingRescheduleRequest higherReq = new BookingRescheduleRequest();
        higherReq.setBookingId(bookingId);
        higherReq.setNewDate(date);
        higherReq.setNewStartTime(LocalTime.of(18, 0));
        higherReq.setNewEndTime(LocalTime.of(19, 0));
        higherReq.setReason("Evening preferred");
        mockMvc.perform(patch("/api/bookings/" + bookingId + "/reschedule")
                        .header("Authorization", "Bearer " + c1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(higherReq)))
                .andExpect(status().isBadRequest());

        // 3. Same-price open 14:00-15:00 succeeds (200) and frees 10:00-11:00
        BookingRescheduleRequest validReq = new BookingRescheduleRequest();
        validReq.setBookingId(bookingId);
        validReq.setNewDate(date);
        validReq.setNewStartTime(LocalTime.of(14, 0));
        validReq.setNewEndTime(LocalTime.of(15, 0));
        validReq.setReason("Afternoon slot works");
        mockMvc.perform(patch("/api/bookings/" + bookingId + "/reschedule")
                        .header("Authorization", "Bearer " + c1Jwt)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.startTime").value("14:00:00"));

        Booking updated = bookingRepository.findById(bookingId).orElseThrow();
        assertEquals(LocalTime.of(14, 0), updated.getStartTime());
        assertNotNull(updated.getRescheduledAt());

        // Original 10:00-11:00 slot is now free for C2 to book
        BookingDto rebookOriginal = bookingService.createBooking(c2.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(date)
                .startTime(LocalTime.of(10, 0))
                .endTime(LocalTime.of(11, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        assertEquals(BookingStatus.PENDING, rebookOriginal.getBookingStatus());
    }

    @Test
    void customerBookingsArrangeActiveBeforeCancelled() {
        String tag = UUID.randomUUID().toString().substring(0, 8);
        TurfListing turf = createTestTurf(tag);
        User c = createCustomer(tag + "_ord");
        LocalDate futureCancelledDate = timeProvider.today().plusDays(12);
        LocalDate completedDate = timeProvider.today().plusDays(6);
        LocalDate activeDate = timeProvider.today().plusDays(8);

        // 1. Future CANCELLED booking
        BookingDto cancelledDto = bookingService.createBooking(c.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(futureCancelledDate)
                .startTime(LocalTime.of(18, 0))
                .endTime(LocalTime.of(19, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        Booking cancelled = bookingRepository.findById(UUID.fromString(cancelledDto.getBookingId())).orElseThrow();
        cancelled.setBookingStatus(BookingStatus.CANCELLED);
        bookingRepository.saveAndFlush(cancelled);

        // 2. COMPLETED booking
        BookingDto completedDto = bookingService.createBooking(c.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(completedDate)
                .startTime(LocalTime.of(8, 0))
                .endTime(LocalTime.of(9, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        Booking completed = bookingRepository.findById(UUID.fromString(completedDto.getBookingId())).orElseThrow();
        completed.setBookingStatus(BookingStatus.COMPLETED);
        bookingRepository.saveAndFlush(completed);

        // 3. CONFIRMED booking
        BookingDto confirmedDto = bookingService.createBooking(c.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(activeDate)
                .startTime(LocalTime.of(10, 0))
                .endTime(LocalTime.of(11, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);
        Booking confirmed = bookingRepository.findById(UUID.fromString(confirmedDto.getBookingId())).orElseThrow();
        confirmed.setBookingStatus(BookingStatus.CONFIRMED);
        bookingRepository.saveAndFlush(confirmed);

        // 4. PENDING booking
        BookingDto pendingDto = bookingService.createBooking(c.getId(), CreateBookingRequest.builder()
                .turfId(turf.getId())
                .bookingDate(activeDate)
                .startTime(LocalTime.of(11, 0))
                .endTime(LocalTime.of(12, 0))
                .paymentMethod(PaymentMethod.FULL_ONLINE)
                .build(), null);

        var page = bookingService.getUserBookings(c.getId(), 1, 50);
        assertEquals(4, page.getContent().size());
        assertEquals(confirmedDto.getBookingId(), page.getContent().get(0).getBookingId());
        assertEquals(pendingDto.getBookingId(), page.getContent().get(1).getBookingId());
        assertEquals(completedDto.getBookingId(), page.getContent().get(2).getBookingId());
        assertEquals(cancelledDto.getBookingId(), page.getContent().get(3).getBookingId());
    }
}
