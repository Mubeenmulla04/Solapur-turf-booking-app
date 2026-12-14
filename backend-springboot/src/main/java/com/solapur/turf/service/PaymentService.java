package com.solapur.turf.service;

import com.razorpay.Order;
import com.razorpay.RazorpayClient;
import com.razorpay.Utils;
import com.solapur.turf.dto.*;
import com.solapur.turf.entity.Booking;
import com.solapur.turf.entity.Transaction;
import com.solapur.turf.entity.User;
import com.solapur.turf.enums.BookingStatus;
import com.solapur.turf.enums.PaymentStatus;
import com.solapur.turf.enums.TransactionStatus;
import com.solapur.turf.enums.TransactionType;
import com.solapur.turf.exception.ApiException;
import com.solapur.turf.repository.BookingRepository;
import com.solapur.turf.repository.TransactionRepository;
import com.solapur.turf.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.json.JSONObject;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class PaymentService {

    private final RazorpayClient razorpayClient;
    private final TransactionRepository transactionRepository;
    private final BookingRepository bookingRepository;
    private final UserRepository userRepository;
    private final WalletService walletService;
    private final NotificationService notificationService;
    private final EmailService emailService;

    @Value("${razorpay.key.secret}")
    private String keySecret;

    @Value("${razorpay.webhook.secret:}")
    private String webhookSecret;

    @org.springframework.transaction.annotation.Transactional
    public void handleWebhook(String payload, String signature) {
        try {
            // Verify signature
            if (webhookSecret == null || webhookSecret.isBlank()) {
                throw new ApiException("Webhook secret not configured", HttpStatus.SERVICE_UNAVAILABLE);
            }
            {
                boolean isValid = Utils.verifyWebhookSignature(payload, signature, webhookSecret);
                if (!isValid) {
                    log.error("Invalid webhook signature received from Razorpay");
                    throw new ApiException("Invalid webhook signature", HttpStatus.BAD_REQUEST);
                }
            }

            JSONObject event = new JSONObject(payload);
            String eventName = event.getString("event");
            if (!"payment.captured".equals(eventName) && !"payment.failed".equals(eventName)) return;
            JSONObject paymentEntity = event.getJSONObject("payload")
                    .getJSONObject("payment")
                    .getJSONObject("entity");

            String orderId = paymentEntity.optString("order_id");
            String paymentId = paymentEntity.optString("id");

            log.info("Processing Razorpay webhook event: {} for order: {}", eventName, orderId);

            if (orderId == null || orderId.isEmpty()) return;

            Transaction transaction = transactionRepository.findByGatewayOrderIdForUpdate(orderId).orElse(null);
            if (transaction == null) {
                log.warn("Transaction not found for orderId: {}", orderId);
                return;
            }

            if ("payment.captured".equals(eventName)) {
                if (transaction.getStatus() != TransactionStatus.SUCCESS) {
                    validateCapturedPayment(transaction, paymentEntity, paymentId);
                    processSuccessfulPayment(transaction, paymentId, signature);
                }
            } else if ("payment.failed".equals(eventName)) {
                if (transaction.getStatus() == TransactionStatus.PENDING) {
                    processFailedPayment(transaction, paymentId, paymentEntity.optString("error_description"));
                }
            }
        } catch (Exception e) {
            log.error("Error processing Razorpay webhook: {}", e.getMessage());
            if (e instanceof ApiException apiException) throw apiException;
            throw new ApiException("Webhook processing failed", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    private void validateCapturedPayment(Transaction transaction, JSONObject payment, String paymentId) {
        if (paymentId == null || paymentId.isBlank()
                || !"captured".equals(payment.optString("status"))
                || !"INR".equals(payment.optString("currency"))
                || !transaction.getGatewayOrderId().equals(payment.optString("order_id"))
                || transaction.getAmount().movePointRight(2).longValueExact() != payment.optLong("amount", -1)) {
            throw new ApiException("Captured payment does not match order", HttpStatus.CONFLICT);
        }
    }

    private void processSuccessfulPayment(Transaction transaction, String paymentId, String signature) {
        if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT) {
            Booking booking = bookingRepository.findByIdForUpdate(transaction.getBooking().getId())
                    .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));
            if (booking.getBookingStatus() != BookingStatus.PENDING
                    || booking.getPaymentStatus() == PaymentStatus.PAID) {
                log.error("Captured payment requires manual reconciliation: order {}", transaction.getGatewayOrderId());
                throw new ApiException("Booking requires payment reconciliation", HttpStatus.CONFLICT);
            }
        }
        transaction.setGatewayPaymentId(paymentId);
        transaction.setGatewaySignature(signature);
        transaction.setStatus(TransactionStatus.SUCCESS);
        transactionRepository.save(transaction);

        if (transaction.getTransactionType() == TransactionType.WALLET_TOPUP) {
            TopUpRequest topUpRequest = new TopUpRequest();
            topUpRequest.setAmount(transaction.getAmount());
            topUpRequest.setTransactionReference(paymentId);
            walletService.addFunds(transaction.getUser().getId(), topUpRequest);
            
            notificationService.sendPushNotification(transaction.getUser().getFcmToken(), 
                "Wallet Recharged 💰", "₹" + transaction.getAmount() + " added to your wallet.");
        } else if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT && transaction.getBooking() != null) {
            Booking booking = transaction.getBooking();
            booking.setPaymentStatus(PaymentStatus.PAID);
            booking.setBookingStatus(BookingStatus.CONFIRMED);
            bookingRepository.save(booking);

            notificationService.sendPushNotification(transaction.getUser().getFcmToken(), 
                "Slot Confirmed! 🏟️", "Your booking at " + booking.getTurf().getName() + " is confirmed.");

            try {
                emailService.sendBookingConfirmation(
                    booking.getUser().getEmail(),
                    booking.getUser().getFullName(),
                    booking.getTurf().getName(),
                    booking.getBookingDate().toString(),
                    booking.getStartTime().toString(),
                    booking.getEndTime().toString(),
                    booking.getId().toString(),
                    booking.getFinalAmount() != null ? booking.getFinalAmount().doubleValue() : 0
                );
            } catch (Exception e) {
                log.error("Failed to send webhook success email: {}", e.getMessage());
            }
        }
        log.info("Successfully processed payment via webhook for order: {}", transaction.getGatewayOrderId());
    }

    private void processFailedPayment(Transaction transaction, String paymentId, String error) {
        transaction.setStatus(TransactionStatus.FAILED);
        transaction.setGatewayPaymentId(paymentId);
        transaction.setError(error);
        transactionRepository.save(transaction);

        if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT && transaction.getBooking() != null) {
            Booking booking = transaction.getBooking();
            booking.setPaymentStatus(PaymentStatus.FAILED);
            booking.setBookingStatus(BookingStatus.CANCELLED);
            booking.setCancellationReason("Payment failed: " + error);
            bookingRepository.save(booking);

            notificationService.sendPushNotification(transaction.getUser().getFcmToken(), 
                "Payment Failed ⚠️", "Your payment for " + booking.getTurf().getName() + " failed.");
        }
        log.info("Marked payment as FAILED via webhook for order: {}", transaction.getGatewayOrderId());
    }

    public PaymentOrderResponse createOrder(PaymentOrderRequest request, UUID userId) {
        try {
            User user = userRepository.findById(userId)
                    .orElseThrow(() -> new ApiException("User not found", HttpStatus.NOT_FOUND));
            if (!"INR".equals(request.getCurrency())) {
                throw new ApiException("Only INR is supported", HttpStatus.BAD_REQUEST);
            }
            TransactionType txType = TransactionType.valueOf(request.getTransactionType());
            Booking booking = null;
            BigDecimal payable = request.getAmount();
            if (txType == TransactionType.BOOKING_PAYMENT) {
                if (request.getBookingId() == null) {
                    throw new ApiException("Booking is required", HttpStatus.BAD_REQUEST);
                }
                booking = bookingRepository.findById(request.getBookingId())
                        .orElseThrow(() -> new ApiException("Booking not found", HttpStatus.NOT_FOUND));
                if (!booking.getUser().getId().equals(userId)) {
                    throw new ApiException("Booking does not belong to you", HttpStatus.FORBIDDEN);
                }
                if (booking.getBookingStatus() == BookingStatus.CANCELLED
                        || booking.getBookingStatus() == BookingStatus.COMPLETED
                        || booking.getPaymentStatus() == PaymentStatus.PAID
                        || booking.getPaymentStatus() == PaymentStatus.REFUNDED) {
                    throw new ApiException("Booking is not payable", HttpStatus.CONFLICT);
                }
                payable = booking.getAdvanceAmount();
                if (payable == null || request.getAmount() == null
                        || payable.compareTo(request.getAmount()) != 0) {
                    throw new ApiException("Payment amount does not match booking", HttpStatus.BAD_REQUEST);
                }
            } else if (request.getBookingId() != null) {
                throw new ApiException("Unexpected booking reference", HttpStatus.BAD_REQUEST);
            }
            if (payable == null || payable.compareTo(BigDecimal.ONE) < 0) {
                throw new ApiException("Invalid payment amount", HttpStatus.BAD_REQUEST);
            }
            int amount = payable.movePointRight(2).intValueExact();
            JSONObject orderRequest = new JSONObject();
            orderRequest.put("amount", amount);
            orderRequest.put("currency", "INR");
            orderRequest.put("receipt", "txn_" + System.currentTimeMillis());
            Order order = razorpayClient.orders.create(orderRequest);

            // Save Transaction to DB
            Transaction transaction = Transaction.builder()
                    .user(user)
                    .booking(booking)
                    .transactionType(txType)
                    .amount(payable)
                    .gatewayOrderId(order.get("id"))
                    .status(TransactionStatus.PENDING)
                    .build();

            transactionRepository.save(transaction);

            return PaymentOrderResponse.builder()
                    .id(order.get("id"))
                    .currency(order.get("currency"))
                    .amount(order.get("amount"))
                    .status(order.get("status"))
                    .build();

        } catch (Exception e) {
            log.error("Error creating Razorpay order: {}", e.getMessage());
            if (e instanceof ApiException apiException) throw apiException;
            throw new ApiException("Could not create payment order", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @org.springframework.transaction.annotation.Transactional
    public boolean verifySignature(PaymentVerificationRequest request, UUID userId) {
        try {
            JSONObject options = new JSONObject();
            options.put("razorpay_order_id", request.getRazorpayOrderId());
            options.put("razorpay_payment_id", request.getRazorpayPaymentId());
            options.put("razorpay_signature", request.getRazorpaySignature());

            boolean isValid = Utils.verifyPaymentSignature(options, keySecret);

            if (isValid) {
                Transaction transaction = transactionRepository.findByGatewayOrderIdForUpdate(request.getRazorpayOrderId())
                        .orElseThrow(() -> new ApiException("Transaction not found", HttpStatus.NOT_FOUND));

                if (!transaction.getUser().getId().equals(userId)) {
                    log.warn("User {} tried to verify transaction {} belonging to user {}", userId, transaction.getId(), transaction.getUser().getId());
                    throw new ApiException("Transaction does not belong to you", HttpStatus.FORBIDDEN);
                }

                if (transaction.getStatus() == TransactionStatus.SUCCESS) {
                    return true; // Already processed
                }

                com.razorpay.Payment payment = razorpayClient.payments.fetch(request.getRazorpayPaymentId());
                validateCapturedPayment(transaction, payment.toJson(), request.getRazorpayPaymentId());
                processSuccessfulPayment(transaction, request.getRazorpayPaymentId(), request.getRazorpaySignature());
            }
            return isValid;
        } catch (Exception e) {
            log.error("Signature verification failed: {}", e.getMessage());
            if (e instanceof ApiException apiException) throw apiException;
            throw new ApiException("Payment verification failed", HttpStatus.BAD_REQUEST);
        }
    }

    @org.springframework.transaction.annotation.Transactional
    public void handlePaymentFailure(PaymentFailureRequest request, UUID userId) {
        try {
            Transaction transaction = transactionRepository.findByGatewayOrderIdForUpdate(request.getRazorpayOrderId())
                    .orElseThrow(() -> new ApiException("Transaction not found", HttpStatus.NOT_FOUND));

            if (!transaction.getUser().getId().equals(userId)) {
                log.warn("User {} tried to report failure for transaction {} belonging to user {}", userId, transaction.getId(), transaction.getUser().getId());
                throw new ApiException("Transaction does not belong to you", HttpStatus.FORBIDDEN);
            }

            if (transaction.getStatus() != TransactionStatus.PENDING) return;
            transaction.setStatus(TransactionStatus.FAILED);
            transaction.setGatewayPaymentId(request.getRazorpayPaymentId());
            transaction.setError(request.getErrorCode() + ": " + request.getErrorDescription());
            transactionRepository.save(transaction);

            if (transaction.getTransactionType() == TransactionType.BOOKING_PAYMENT && transaction.getBooking() != null) {
                Booking booking = transaction.getBooking();
                // If it was a booking, maybe mark it as failed or keep it pending for a retry
                // Let's mark it as FAILED if it was strictly an online payment attempt
                booking.setPaymentStatus(PaymentStatus.FAILED);
                booking.setBookingStatus(BookingStatus.CANCELLED);
                booking.setCancellationReason("Payment failure: " + request.getErrorDescription());
                bookingRepository.save(booking);
            }
        } catch (Exception e) {
            log.error("Error handling payment failure: {}", e.getMessage());
            if (e instanceof ApiException apiException) throw apiException;
            throw new ApiException("Payment failure processing failed", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    public boolean processRefund(PaymentRefundRequest request) {
        try {
            // Find the original transaction
            Transaction originalTransaction = transactionRepository.findByGatewayPaymentId(request.getTransactionId())
                    .orElseThrow(() -> new ApiException("Original transaction not found", HttpStatus.NOT_FOUND));

            // Razorpay refund
            JSONObject refundRequest = new JSONObject();
            refundRequest.put("payment_id", request.getTransactionId());
            if (request.getAmount() != null) {
                refundRequest.put("amount", request.getAmount().multiply(new BigDecimal(100)).intValue());
            }

            com.razorpay.Refund razorpayRefund = razorpayClient.payments.refund(refundRequest);

            // Record refund transaction
            Transaction refundTransaction = Transaction.builder()
                    .user(originalTransaction.getUser())
                    .booking(originalTransaction.getBooking())
                    .transactionType(TransactionType.REFUND)
                    .amount(request.getAmount() != null ? request.getAmount() : originalTransaction.getAmount())
                    .gatewayOrderId(originalTransaction.getGatewayOrderId())
                    .gatewayPaymentId(razorpayRefund.get("id"))
                    .status(TransactionStatus.SUCCESS)
                    .build();

            transactionRepository.save(refundTransaction);

            // Update booking if applicable
            if (originalTransaction.getBooking() != null) {
                Booking booking = originalTransaction.getBooking();
                booking.setPaymentStatus(PaymentStatus.REFUNDED);
                bookingRepository.save(booking);
            }

            return true;
        } catch (Exception e) {
            log.error("Error processing Razorpay refund: {}", e.getMessage());
            return false;
        }
    }

    public boolean processRefundByBookingId(UUID bookingId, BigDecimal amount, String reason) {
        try {
            Transaction originalTransaction = transactionRepository.findByBookingIdAndStatusAndTransactionType(
                    bookingId, TransactionStatus.SUCCESS, TransactionType.BOOKING_PAYMENT)
                    .orElseThrow(() -> new ApiException("Successful booking transaction not found", HttpStatus.NOT_FOUND));

            PaymentRefundRequest refundRequest = new PaymentRefundRequest();
            refundRequest.setTransactionId(originalTransaction.getGatewayPaymentId());
            refundRequest.setAmount(amount);
            refundRequest.setReason(reason);

            return processRefund(refundRequest);
        } catch (Exception e) {
            log.error("Error processing refund for booking {}: {}", bookingId, e.getMessage());
            return false;
        }
    }
}
