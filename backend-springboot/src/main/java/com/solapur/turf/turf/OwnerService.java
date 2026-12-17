package com.solapur.turf.turf;

import com.razorpay.Order;
import com.razorpay.Payment;
import com.razorpay.RazorpayClient;
import com.razorpay.Utils;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.common.TimeProvider;
import com.solapur.turf.common.ValidationUtil;
import com.solapur.turf.notification.EmailService;
import com.solapur.turf.payment.PaymentService;
import com.solapur.turf.payment.Transaction;
import com.solapur.turf.payment.TransactionRepository;
import com.solapur.turf.payment.TransactionStatus;
import com.solapur.turf.payment.TransactionType;
import com.solapur.turf.user.User;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.json.JSONObject;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;

@Service
@RequiredArgsConstructor
@Slf4j
public class OwnerService {

    public static final BigDecimal SUBSCRIPTION_FEE_INR = new BigDecimal("699.00");

    private final TurfOwnerRepository turfOwnerRepository;
    private final TurfListingRepository turfListingRepository;
    private final TransactionRepository transactionRepository;
    private final RazorpayClient razorpayClient;
    private final EmailService emailService;
    private final FileStorageService fileStorageService;
    private final TimeProvider timeProvider;
    private final Environment environment;

    @Value("${razorpay.key.id:}")
    private String razorpayKeyId;

    @Value("${razorpay.key.secret:}")
    private String razorpayKeySecret;

    @Transactional
    public Map<String, Object> getOwnerProfile(User user) {
        Optional<TurfOwner> ownerOpt = turfOwnerRepository.findByUserId(user.getId());
        if (ownerOpt.isEmpty()) {
            return new LinkedHashMap<>();
        }

        TurfOwner owner = ownerOpt.get();
        LocalDateTime now = timeProvider.nowDateTime();

        boolean updated = false;
        if ("TRIAL".equalsIgnoreCase(owner.getSubscriptionStatus())
                && owner.getTrialEndsAt() != null
                && now.isAfter(owner.getTrialEndsAt())) {
            owner.setSubscriptionStatus("EXPIRED");
            updated = true;
        }
        if ("ACTIVE".equalsIgnoreCase(owner.getSubscriptionStatus())
                && owner.getSubscriptionExpiresAt() != null
                && now.isAfter(owner.getSubscriptionExpiresAt())) {
            owner.setSubscriptionStatus("EXPIRED");
            updated = true;
        }
        if (updated) {
            turfOwnerRepository.save(owner);
        }

        return buildProfileMap(owner);
    }

    @Transactional
    public Map<String, Object> updateOwnerProfile(User user, Map<String, Object> requestData) {
        LocalDateTime now = timeProvider.nowDateTime();
        Optional<TurfOwner> ownerOpt = turfOwnerRepository.findByUserId(user.getId());
        TurfOwner owner = ownerOpt.orElseGet(() -> {
            TurfOwner newOwner = new TurfOwner();
            newOwner.setUser(user);
            newOwner.setBusinessName("Your Business");
            newOwner.setContactNumber("Not Set");
            newOwner.setAddressLine1("Not Set");
            newOwner.setCity("Not Set");
            newOwner.setState("Not Set");
            newOwner.setPinCode("Not Set");
            newOwner.setUpiId("Not Set");
            newOwner.setVerificationStatus(VerificationStatus.PENDING);
            newOwner.setTrialStartsAt(now);
            newOwner.setTrialEndsAt(now.plusDays(30));
            newOwner.setSubscriptionStatus("TRIAL");
            return newOwner;
        });

        if (requestData.containsKey("contactNumber")) {
            owner.setContactNumber(cleanField(requestData, "contactNumber"));
        }
        if (requestData.containsKey("businessName")) {
            owner.setBusinessName(cleanField(requestData, "businessName"));
        }
        if (requestData.containsKey("upiId")) {
            owner.setUpiId(cleanField(requestData, "upiId"));
        }
        if (requestData.containsKey("bankAccountNumber")) {
            owner.setBankAccountNumber(cleanField(requestData, "bankAccountNumber"));
        }
        if (requestData.containsKey("ifscCode")) {
            owner.setIfscCode(cleanField(requestData, "ifscCode"));
        }
        if (requestData.containsKey("gstNumber")) {
            owner.setGstNumber(cleanField(requestData, "gstNumber"));
        }
        if (requestData.containsKey("panNumber")) {
            owner.setPanNumber(cleanField(requestData, "panNumber"));
        }
        if (requestData.containsKey("verificationDocuments")) {
            Object docs = requestData.get("verificationDocuments");
            if (docs instanceof Map<?, ?> rawMap) {
                Map<String, Object> cleanedDocs = new HashMap<>();
                rawMap.forEach((key, val) -> {
                    if (key instanceof String k && val instanceof String v) {
                        cleanedDocs.put(k, ValidationUtil.sanitizeInput(v));
                    }
                });
                owner.setVerificationDocuments(cleanedDocs);
            } else if (docs == null) {
                owner.setVerificationDocuments(null);
            } else {
                throw new ApiException("Invalid format for verificationDocuments", HttpStatus.BAD_REQUEST);
            }
        }
        if (requestData.containsKey("addressLine1")) {
            owner.setAddressLine1(cleanField(requestData, "addressLine1"));
        }
        if (requestData.containsKey("addressLine2")) {
            owner.setAddressLine2(cleanField(requestData, "addressLine2"));
        }
        if (requestData.containsKey("city")) {
            owner.setCity(cleanField(requestData, "city"));
        }
        if (requestData.containsKey("state")) {
            owner.setState(cleanField(requestData, "state"));
        }
        if (requestData.containsKey("pinCode")) {
            owner.setPinCode(cleanField(requestData, "pinCode"));
        }

        turfOwnerRepository.save(owner);
        return buildProfileMap(owner);
    }

    @Transactional
    public Map<String, Object> createSubscriptionOrder(User user) {
        boolean isProd = Arrays.stream(environment.getActiveProfiles())
                .anyMatch(p -> "prod".equalsIgnoreCase(p) || "production".equalsIgnoreCase(p));
        boolean sandboxMode = !isProd && isDummyGatewayMode();

        if (!sandboxMode && (razorpayKeyId == null || razorpayKeyId.isBlank()
                || razorpayKeySecret == null || razorpayKeySecret.isBlank())) {
            throw new ApiException("Payment gateway not configured", HttpStatus.SERVICE_UNAVAILABLE);
        }
        try {
            int paise = SUBSCRIPTION_FEE_INR.movePointRight(2).intValueExact();
            String orderId;
            if (sandboxMode) {
                orderId = "order_dev_sub_" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
                log.debug("Generated local dev sandbox subscription orderId={}", orderId);
            } else {
                JSONObject orderRequest = new JSONObject();
                orderRequest.put("amount", paise);
                orderRequest.put("currency", "INR");
                orderRequest.put("receipt", "sub_" + user.getId().toString().substring(0, 8) + "_" + System.currentTimeMillis() % 10000);
                orderRequest.put("notes", new JSONObject().put("purpose", "Monthly Subscription"));

                Order order = razorpayClient.orders.create(orderRequest);
                orderId = order.get("id");
            }

            transactionRepository.save(Transaction.builder()
                    .user(user)
                    .transactionType(TransactionType.OWNER_SUBSCRIPTION)
                    .amount(SUBSCRIPTION_FEE_INR)
                    .gatewayOrderId(orderId)
                    .status(TransactionStatus.PENDING)
                    .build());

            Map<String, Object> response = new LinkedHashMap<>();
            response.put("orderId", orderId);
            response.put("amount", paise);
            response.put("currency", "INR");
            response.put("keyId", razorpayKeyId);
            return response;
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.error("Failed to create subscription order: {}", e.getMessage());
            throw new ApiException("Failed to create subscription order", HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }

    @Transactional
    public Map<String, Object> renewSubscription(User user, Map<String, String> body) {
        TurfOwner owner = turfOwnerRepository.findByUserId(user.getId())
                .orElseThrow(() -> new ApiException("Profile not found", HttpStatus.NOT_FOUND));

        if (razorpayKeySecret == null || razorpayKeySecret.isBlank()) {
            throw new ApiException("Payment gateway not configured", HttpStatus.SERVICE_UNAVAILABLE);
        }
        if (body == null || !body.containsKey("razorpayPaymentId")
                || !body.containsKey("razorpayOrderId")
                || !body.containsKey("razorpaySignature")) {
            throw new ApiException("Payment verification details (paymentId, orderId, signature) are required",
                    HttpStatus.BAD_REQUEST);
        }

        String paymentId = body.get("razorpayPaymentId");
        String orderId = body.get("razorpayOrderId");
        String signature = body.get("razorpaySignature");

        try {
            JSONObject options = new JSONObject();
            options.put("razorpay_order_id", orderId);
            options.put("razorpay_payment_id", paymentId);
            options.put("razorpay_signature", signature);
            if (!Utils.verifyPaymentSignature(options, razorpayKeySecret)) {
                throw new ApiException("Invalid payment signature", HttpStatus.BAD_REQUEST);
            }
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            throw new ApiException("Payment verification failed: " + e.getMessage(), HttpStatus.BAD_REQUEST);
        }

        Transaction tx = transactionRepository.findByGatewayOrderIdForUpdate(orderId)
                .orElseThrow(() -> new ApiException("Subscription order record not found", HttpStatus.NOT_FOUND));

        if (!tx.getUser().getId().equals(user.getId())
                || tx.getTransactionType() != TransactionType.OWNER_SUBSCRIPTION) {
            throw new ApiException("Order does not belong to this owner subscription", HttpStatus.FORBIDDEN);
        }

        if (tx.getStatus() == TransactionStatus.SUCCESS) {
            if (paymentId.equals(tx.getGatewayPaymentId())) {
                return buildProfileMap(owner);
            }
            throw new ApiException("Subscription order already redeemed", HttpStatus.CONFLICT);
        }

        Optional<Transaction> usedPayment = transactionRepository.findByGatewayPaymentId(paymentId);
        if (usedPayment.isPresent() && !usedPayment.get().getId().equals(tx.getId())) {
            throw new ApiException("Payment ID already used for another transaction", HttpStatus.CONFLICT);
        }

        if (!isDummyGatewayMode()) {
            try {
                Payment payment = razorpayClient.payments.fetch(paymentId);
                JSONObject json = payment.toJson();
                String status = json.optString("status", "");
                String currency = json.optString("currency", "");
                long amountPaise = json.optLong("amount", 0L);
                String fetchedOrderId = json.optString("order_id", "");

                if (!"captured".equalsIgnoreCase(status)) {
                    throw new ApiException("Subscription payment not captured (status: " + status + ")",
                            HttpStatus.BAD_REQUEST);
                }
                if (!"INR".equalsIgnoreCase(currency) || amountPaise < 69900L) {
                    throw new ApiException("Subscription payment currency/amount mismatch", HttpStatus.BAD_REQUEST);
                }
                if (!fetchedOrderId.isBlank() && !fetchedOrderId.equals(orderId)) {
                    throw new ApiException("Subscription payment does not match order", HttpStatus.BAD_REQUEST);
                }
            } catch (ApiException e) {
                throw e;
            } catch (Exception e) {
                throw new ApiException("Failed to verify captured payment with gateway", HttpStatus.BAD_GATEWAY);
            }
        }

        tx.setGatewayPaymentId(paymentId);
        tx.setGatewaySignature(signature);
        tx.setStatus(TransactionStatus.SUCCESS);
        transactionRepository.save(tx);

        LocalDateTime now = timeProvider.nowDateTime();
        LocalDateTime newExpiry = now.plusDays(30);
        if (owner.getSubscriptionExpiresAt() != null && owner.getSubscriptionExpiresAt().isAfter(now)) {
            newExpiry = owner.getSubscriptionExpiresAt().plusDays(30);
        }
        owner.setSubscriptionExpiresAt(newExpiry);
        owner.setSubscriptionStatus("ACTIVE");
        turfOwnerRepository.save(owner);

        try {
            emailService.sendSubscriptionRenewal(
                    user.getEmail(),
                    user.getFullName(),
                    owner.getBusinessName(),
                    newExpiry);
        } catch (Exception ignored) {
        }

        return buildProfileMap(owner);
    }

    @Transactional
    public Map<String, Object> uploadVerificationDocument(User user, MultipartFile file, String documentType) {
        if (documentType == null || !documentType.trim().matches("^[A-Za-z0-9_-]{2,40}$")) {
            throw new ApiException("Invalid documentType (use 2-40 alphanumeric, '_' or '-' characters)",
                    HttpStatus.BAD_REQUEST);
        }
        TurfOwner owner = turfOwnerRepository.findByUserId(user.getId())
                .orElseThrow(() -> new ApiException("Owner profile not found", HttpStatus.NOT_FOUND));

        String folder = "documents/" + owner.getId();
        String fileUrl = fileStorageService.storeFile(file, folder);

        Map<String, Object> docs = owner.getVerificationDocuments();
        if (docs == null) {
            docs = new HashMap<>();
        }
        docs.put(documentType.trim(), fileUrl);
        owner.setVerificationDocuments(docs);
        turfOwnerRepository.save(owner);

        return buildProfileMap(owner);
    }

    @Scheduled(cron = "0 15 0 * * ?", zone = "Asia/Kolkata")
    @Transactional
    public void expireTrialsAndSubscriptions() {
        LocalDateTime now = timeProvider.nowDateTime();
        int expiredTrials = turfOwnerRepository.expireTrialsBefore(now);
        int expiredSubs = turfOwnerRepository.expireSubscriptionsBefore(now);
        if (expiredTrials > 0 || expiredSubs > 0) {
            log.info("Expired owner plans: trials={}, subscriptions={}", expiredTrials, expiredSubs);
        }
    }

    private boolean isDummyGatewayMode() {
        return PaymentService.isSandboxKey(razorpayKeyId);
    }

    private String cleanField(Map<String, Object> data, String key) {
        Object val = data.get(key);
        if (val == null) {
            return null;
        }
        if (!(val instanceof String str)) {
            throw new ApiException("Invalid data type for " + key + ": expected string", HttpStatus.BAD_REQUEST);
        }
        return ValidationUtil.sanitizeInput(str);
    }

    private Map<String, Object> buildProfileMap(TurfOwner owner) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("ownerId", owner.getId());
        data.put("businessName", owner.getBusinessName());
        data.put("contactNumber", owner.getContactNumber());
        data.put("addressLine1", owner.getAddressLine1());
        data.put("addressLine2", owner.getAddressLine2());
        data.put("city", owner.getCity());
        data.put("state", owner.getState());
        data.put("pinCode", owner.getPinCode());
        data.put("upiId", owner.getUpiId());
        data.put("bankAccountNumber", owner.getBankAccountNumber());
        data.put("ifscCode", owner.getIfscCode());
        data.put("gstNumber", owner.getGstNumber());
        data.put("panNumber", owner.getPanNumber());
        data.put("verificationDocuments", owner.getVerificationDocuments());
        data.put("verificationStatus", owner.getVerificationStatus().name());
        data.put("totalEarnings", owner.getTotalEarnings());
        data.put("pendingSettlement", owner.getPendingSettlement());
        data.put("isActive", owner.isActive());
        data.put("subscriptionStatus", owner.getSubscriptionStatus());
        data.put("trialEndsAt", owner.getTrialEndsAt() != null ? owner.getTrialEndsAt().toString() : null);
        data.put("subscriptionExpiresAt",
                owner.getSubscriptionExpiresAt() != null ? owner.getSubscriptionExpiresAt().toString() : null);

        List<TurfListing> turfs = turfListingRepository.findByOwnerId(owner.getId());
        data.put("turfIds", turfs.stream().map(TurfListing::getId).toList());

        return data;
    }
}
