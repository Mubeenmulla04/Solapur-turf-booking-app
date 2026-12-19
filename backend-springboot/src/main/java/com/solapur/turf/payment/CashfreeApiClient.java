package com.solapur.turf.payment;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.solapur.turf.common.ApiException;
import com.solapur.turf.config.CashfreeConfig;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Low-level HTTP client for Cashfree PG & Easy Split APIs (v2025-01-01).
 *
 * <p>Uses {@link CashfreeConfig} credentials strictly on the backend. When placeholder keys are
 * configured in non-production profiles ({@code dev}/{@code test}/{@code pgtest}), deterministic
 * in-memory sandbox simulation handles local/test traffic without external network calls.</p>
 */
@Component
@Slf4j
public class CashfreeApiClient {

    private final RestClient cashfreeRestClient;
    private final CashfreeConfig cashfreeConfig;
    private final ObjectMapper objectMapper;

    // In-memory store strictly for non-production placeholder/test simulation
    private final Map<String, SimulatedOrder> simulatedOrders = new ConcurrentHashMap<>();
    private final Map<String, List<GatewayPayment>> simulatedPayments = new ConcurrentHashMap<>();
    private final Map<String, GatewayVendorResult> simulatedVendors = new ConcurrentHashMap<>();
    private final Map<String, GatewayRefundResult> simulatedRefunds = new ConcurrentHashMap<>();

    public CashfreeApiClient(
            @Qualifier("cashfreeRestClient") RestClient cashfreeRestClient,
            CashfreeConfig cashfreeConfig,
            ObjectMapper objectMapper) {
        this.cashfreeRestClient = cashfreeRestClient;
        this.cashfreeConfig = cashfreeConfig;
        this.objectMapper = objectMapper;
    }

    public record SplitInstruction(String vendorId, BigDecimal amount) {}

    public record GatewayOrderResult(
            String orderId,
            String cfOrderId,
            String paymentSessionId,
            String orderStatus,
            BigDecimal orderAmount,
            String orderCurrency
    ) {}

    public record GatewayPayment(
            String cfPaymentId,
            String orderId,
            String paymentStatus,
            BigDecimal paymentAmount,
            String paymentCurrency,
            String paymentMethod,
            String upiApp,
            String bankReference,
            String paymentTime,
            String paymentMessage
    ) {}

    public record GatewayVendorResult(
            String vendorId,
            String status,
            String kycStatus,
            boolean verified,
            String rawStatus
    ) {}

    public record GatewayRefundResult(
            String refundId,
            String cfRefundId,
            String orderId,
            BigDecimal refundAmount,
            String refundStatus,
            String statusDescription
    ) {}

    private record SimulatedOrder(
            String orderId,
            String cfOrderId,
            String paymentSessionId,
            BigDecimal amount,
            String currency,
            String status,
            List<SplitInstruction> splits
    ) {}

    public boolean isSimulationActive() {
        return !cashfreeConfig.isProductionEnvironment() && !cashfreeConfig.hasRealCredentials();
    }

    public GatewayOrderResult createOrder(
            String orderId,
            BigDecimal amount,
            String currency,
            String customerId,
            String customerName,
            String customerEmail,
            String customerPhone,
            List<SplitInstruction> orderSplits,
            String idempotencyKey) {

        ensureGatewayConfigured();
        BigDecimal normalizedAmount = amount.setScale(2, RoundingMode.HALF_UP);

        if (isSimulationActive()) {
            String cfOrderId = "cf_sim_ord_" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
            String sessionId = "session_sim_" + UUID.randomUUID().toString().replace("-", "");
            SimulatedOrder sim = new SimulatedOrder(
                    orderId,
                    cfOrderId,
                    sessionId,
                    normalizedAmount,
                    currency,
                    "ACTIVE",
                    orderSplits != null ? List.copyOf(orderSplits) : List.of());
            simulatedOrders.put(orderId, sim);
            simulatedPayments.putIfAbsent(orderId, new ArrayList<>());
            log.debug("Cashfree simulation created orderId={}, sessionId={}", orderId, sessionId);
            return new GatewayOrderResult(orderId, cfOrderId, sessionId, "ACTIVE", normalizedAmount, currency);
        }

        Map<String, Object> customerDetails = new LinkedHashMap<>();
        customerDetails.put("customer_id", customerId);
        customerDetails.put("customer_name", customerName != null && !customerName.isBlank() ? customerName : "Solapur Turf Player");
        customerDetails.put("customer_email", customerEmail);
        customerDetails.put("customer_phone", normalizeIndianPhone(customerPhone));

        Map<String, Object> orderMeta = new LinkedHashMap<>();
        if (cashfreeConfig.getNotifyUrl() != null && !cashfreeConfig.getNotifyUrl().isBlank()) {
            orderMeta.put("notify_url", cashfreeConfig.getNotifyUrl().trim());
        }
        orderMeta.put("payment_methods", "upi");

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("order_id", orderId);
        body.put("order_amount", normalizedAmount);
        body.put("order_currency", currency);
        body.put("customer_details", customerDetails);
        body.put("order_meta", orderMeta);

        if (orderSplits != null && !orderSplits.isEmpty()) {
            List<Map<String, Object>> splitList = orderSplits.stream()
                    .map(s -> Map.<String, Object>of(
                            "vendor_id", s.vendorId(),
                            "amount", s.amount().setScale(2, RoundingMode.HALF_UP)))
                    .toList();
            body.put("order_splits", splitList);
        }

        JsonNode response = executePost("/pg/orders", body, idempotencyKey);
        return parseOrderResult(response);
    }

    public GatewayOrderResult fetchOrder(String orderId) {
        ensureGatewayConfigured();
        if (isSimulationActive()) {
            SimulatedOrder sim = simulatedOrders.get(orderId);
            if (sim == null) {
                return new GatewayOrderResult(orderId, "cf_sim_missing", null, "ACTIVE", BigDecimal.ZERO, "INR");
            }
            return new GatewayOrderResult(
                    sim.orderId(), sim.cfOrderId(), sim.paymentSessionId(),
                    sim.status(), sim.amount(), sim.currency());
        }

        JsonNode response = executeGet("/pg/orders/" + orderId);
        return parseOrderResult(response);
    }

    public List<GatewayPayment> fetchOrderPayments(String orderId) {
        ensureGatewayConfigured();
        if (isSimulationActive()) {
            return List.copyOf(simulatedPayments.getOrDefault(orderId, List.of()));
        }

        JsonNode array = executeGet("/pg/orders/" + orderId + "/payments");
        List<GatewayPayment> result = new ArrayList<>();
        if (array != null && array.isArray()) {
            for (JsonNode p : array) {
                String methodGroup = extractPaymentMethodGroup(p);
                String upiApp = extractUpiChannel(p);
                result.add(new GatewayPayment(
                        p.path("cf_payment_id").asText(""),
                        p.path("order_id").asText(orderId),
                        p.path("payment_status").asText(""),
                        p.hasNonNull("payment_amount") ? p.get("payment_amount").decimalValue() : BigDecimal.ZERO,
                        p.path("payment_currency").asText("INR"),
                        methodGroup,
                        upiApp,
                        p.path("bank_reference").asText(null),
                        p.path("payment_time").asText(null),
                        p.path("payment_message").asText(null)
                ));
            }
        }
        return result;
    }

    public GatewayVendorResult createEasySplitVendor(Map<String, Object> vendorPayload) {
        ensureGatewayConfigured();
        String vendorId = String.valueOf(vendorPayload.get("vendor_id"));

        if (isSimulationActive()) {
            GatewayVendorResult sim = new GatewayVendorResult(
                    vendorId,
                    "ACTIVE",
                    "VERIFIED",
                    true,
                    "SIMULATED_ACTIVE");
            simulatedVendors.put(vendorId, sim);
            return sim;
        }

        JsonNode response = executePost("/pg/easy-split/vendors", vendorPayload, "vendor-" + vendorId);
        return parseVendorResult(vendorId, response);
    }

    public GatewayVendorResult fetchEasySplitVendor(String vendorId) {
        ensureGatewayConfigured();
        if (isSimulationActive()) {
            return simulatedVendors.getOrDefault(
                    vendorId,
                    new GatewayVendorResult(vendorId, "NOT_FOUND", "NOT_SUBMITTED", false, "NOT_FOUND"));
        }

        JsonNode response = executeGet("/pg/easy-split/vendors/" + vendorId);
        return parseVendorResult(vendorId, response);
    }

    public String createDeferredOrderSplit(String orderId, List<SplitInstruction> splits, String idempotencyKey) {
        ensureGatewayConfigured();
        if (isSimulationActive()) {
            return "split_sim_" + UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        }

        List<Map<String, Object>> splitList = splits.stream()
                .map(s -> Map.<String, Object>of(
                        "vendor_id", s.vendorId(),
                        "amount", s.amount().setScale(2, RoundingMode.HALF_UP)))
                .toList();
        Map<String, Object> body = Map.of("split", splitList);
        JsonNode response = executePost("/pg/orders/" + orderId + "/splits", body, idempotencyKey);
        return response != null ? response.path("cf_order_id").asText(orderId) : orderId;
    }

    public GatewayRefundResult createRefund(
            String orderId,
            String refundId,
            BigDecimal refundAmount,
            String refundNote,
            List<SplitInstruction> refundSplits,
            String idempotencyKey) {
        ensureGatewayConfigured();
        BigDecimal normalized = refundAmount.setScale(2, RoundingMode.HALF_UP);

        if (isSimulationActive()) {
            String cfRefundId = "cf_ref_sim_" + UUID.randomUUID().toString().replace("-", "").substring(0, 10);
            GatewayRefundResult result = new GatewayRefundResult(
                    refundId,
                    cfRefundId,
                    orderId,
                    normalized,
                    "SUCCESS",
                    "Simulated Cashfree refund processed");
            simulatedRefunds.put(refundId, result);
            return result;
        }

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("refund_id", refundId);
        body.put("refund_amount", normalized);
        body.put("refund_note", refundNote != null ? refundNote : "Booking refund");
        body.put("refund_speed", "STANDARD");

        if (refundSplits != null && !refundSplits.isEmpty()) {
            List<Map<String, Object>> splitList = refundSplits.stream()
                    .map(s -> Map.<String, Object>of(
                            "vendor_id", s.vendorId(),
                            "amount", s.amount().setScale(2, RoundingMode.HALF_UP)))
                    .toList();
            body.put("refund_splits", splitList);
        }

        JsonNode response = executePost("/pg/orders/" + orderId + "/refunds", body, idempotencyKey);
        return parseRefundResult(orderId, refundId, normalized, response);
    }

    public GatewayRefundResult fetchRefund(String orderId, String refundId) {
        ensureGatewayConfigured();
        if (isSimulationActive()) {
            return simulatedRefunds.getOrDefault(
                    refundId,
                    new GatewayRefundResult(refundId, "cf_ref_sim_" + refundId, orderId, BigDecimal.ZERO, "SUCCESS", "Simulated"));
        }

        JsonNode response = executeGet("/pg/orders/" + orderId + "/refunds/" + refundId);
        return parseRefundResult(orderId, refundId, BigDecimal.ZERO, response);
    }

    // ─── Non-production simulation helpers for integration testing ─────────────

    public void seedSimulatedPayment(
            String orderId,
            String cfPaymentId,
            String paymentStatus,
            BigDecimal amount,
            String currency,
            String method,
            String upiApp,
            String bankRef) {
        if (!isSimulationActive()) {
            throw new IllegalStateException("Simulation hooks are only available in non-prod simulation mode");
        }
        GatewayPayment payment = new GatewayPayment(
                cfPaymentId,
                orderId,
                paymentStatus,
                amount.setScale(2, RoundingMode.HALF_UP),
                currency != null ? currency : "INR",
                method != null ? method : "upi",
                upiApp != null ? upiApp : "gpay",
                bankRef != null ? bankRef : "UTR" + cfPaymentId.hashCode(),
                Instant.now().toString(),
                "Simulated status " + paymentStatus);
        simulatedPayments.computeIfAbsent(orderId, k -> new ArrayList<>()).add(payment);
        if ("SUCCESS".equalsIgnoreCase(paymentStatus)) {
            simulatedOrders.computeIfPresent(orderId, (k, existing) -> new SimulatedOrder(
                    existing.orderId(), existing.cfOrderId(), existing.paymentSessionId(),
                    existing.amount(), existing.currency(), "PAID", existing.splits()));
        }
    }

    public void seedSimulatedVendorStatus(String vendorId, String status, String kycStatus, boolean verified) {
        if (!isSimulationActive()) {
            throw new IllegalStateException("Simulation hooks are only available in non-prod simulation mode");
        }
        simulatedVendors.put(vendorId, new GatewayVendorResult(vendorId, status, kycStatus, verified, status));
    }

    public void clearSimulationState() {
        simulatedOrders.clear();
        simulatedPayments.clear();
        simulatedVendors.clear();
        simulatedRefunds.clear();
    }

    // ─── HTTP Helpers ──────────────────────────────────────────────────────────

    private void ensureGatewayConfigured() {
        if (cashfreeConfig.isProductionEnvironment() && !cashfreeConfig.hasRealCredentials()) {
            throw new ApiException("Cashfree credentials are not configured", HttpStatus.SERVICE_UNAVAILABLE);
        }
    }

    private JsonNode executePost(String uri, Object payload, String idempotencyKey) {
        try {
            RestClient.RequestBodySpec spec = cashfreeRestClient.post()
                    .uri(uri)
                    .contentType(MediaType.APPLICATION_JSON)
                    .header("Accept", MediaType.APPLICATION_JSON_VALUE)
                    .header("x-client-id", cashfreeConfig.getAppId())
                    .header("x-client-secret", cashfreeConfig.getSecretKey())
                    .header("x-api-version", cashfreeConfig.getApiVersion());
            if (idempotencyKey != null && !idempotencyKey.isBlank()) {
                spec.header("x-idempotency-key", idempotencyKey);
            }
            String raw = spec.body(payload).retrieve().body(String.class);
            return raw != null && !raw.isBlank() ? objectMapper.readTree(raw) : null;
        } catch (RestClientResponseException ex) {
            throw translateGatewayException(uri, ex);
        } catch (Exception ex) {
            log.error("Cashfree POST {} failed: {}", uri, ex.getMessage());
            throw new ApiException("Payment gateway communication error", HttpStatus.BAD_GATEWAY);
        }
    }

    private JsonNode executeGet(String uri) {
        try {
            String raw = cashfreeRestClient.get()
                    .uri(uri)
                    .header("Accept", MediaType.APPLICATION_JSON_VALUE)
                    .header("x-client-id", cashfreeConfig.getAppId())
                    .header("x-client-secret", cashfreeConfig.getSecretKey())
                    .header("x-api-version", cashfreeConfig.getApiVersion())
                    .retrieve()
                    .body(String.class);
            return raw != null && !raw.isBlank() ? objectMapper.readTree(raw) : null;
        } catch (RestClientResponseException ex) {
            throw translateGatewayException(uri, ex);
        } catch (Exception ex) {
            log.error("Cashfree GET {} failed: {}", uri, ex.getMessage());
            throw new ApiException("Payment gateway communication error", HttpStatus.BAD_GATEWAY);
        }
    }

    private ApiException translateGatewayException(String uri, RestClientResponseException ex) {
        String message = "Gateway error (" + ex.getStatusCode().value() + ")";
        try {
            JsonNode err = objectMapper.readTree(ex.getResponseBodyAsString());
            if (err.hasNonNull("message")) {
                message = err.get("message").asText();
            }
        } catch (Exception ignored) {
        }
        log.warn("Cashfree API {} returned HTTP {}: {}", uri, ex.getStatusCode().value(), message);
        HttpStatus mapped = ex.getStatusCode().is4xxClientError()
                ? HttpStatus.BAD_REQUEST
                : HttpStatus.BAD_GATEWAY;
        return new ApiException("Cashfree error: " + message, mapped);
    }

    private GatewayOrderResult parseOrderResult(JsonNode node) {
        if (node == null) {
            throw new ApiException("Empty Cashfree order response", HttpStatus.BAD_GATEWAY);
        }
        return new GatewayOrderResult(
                node.path("order_id").asText(""),
                node.path("cf_order_id").asText(""),
                node.path("payment_session_id").asText(""),
                node.path("order_status").asText("ACTIVE"),
                node.hasNonNull("order_amount") ? node.get("order_amount").decimalValue() : BigDecimal.ZERO,
                node.path("order_currency").asText("INR")
        );
    }

    private GatewayVendorResult parseVendorResult(String vendorId, JsonNode node) {
        if (node == null) {
            return new GatewayVendorResult(vendorId, "PENDING", "PENDING_VERIFICATION", false, "EMPTY");
        }
        String rawStatus = node.path("status").asText("PENDING");
        String kycStatus = "PENDING_VERIFICATION";
        boolean verified = false;
        if ("ACTIVE".equalsIgnoreCase(rawStatus)) {
            JsonNode docs = node.path("related_docs");
            if (docs.isArray() && !docs.isEmpty()) {
                boolean anyRejected = false;
                boolean allApproved = true;
                for (JsonNode doc : docs) {
                    String docStatus = doc.path("status").asText("");
                    if ("REJECTED".equalsIgnoreCase(docStatus) || "INVALID".equalsIgnoreCase(docStatus)) {
                        anyRejected = true;
                    }
                    if (!"APPROVED".equalsIgnoreCase(docStatus) && !"VERIFIED".equalsIgnoreCase(docStatus)) {
                        allApproved = false;
                    }
                }
                if (anyRejected) {
                    kycStatus = "REJECTED";
                } else if (allApproved) {
                    kycStatus = "VERIFIED";
                    verified = true;
                }
            } else {
                // Cashfree marked vendor ACTIVE when no pending docs remain
                kycStatus = "VERIFIED";
                verified = true;
            }
        }
        return new GatewayVendorResult(
                node.path("vendor_id").asText(vendorId),
                rawStatus,
                kycStatus,
                verified,
                rawStatus);
    }

    private GatewayRefundResult parseRefundResult(String orderId, String refundId, BigDecimal fallbackAmount, JsonNode node) {
        if (node == null) {
            return new GatewayRefundResult(refundId, null, orderId, fallbackAmount, "PENDING", "Pending");
        }
        return new GatewayRefundResult(
                node.path("refund_id").asText(refundId),
                node.path("cf_refund_id").asText(null),
                node.path("order_id").asText(orderId),
                node.hasNonNull("refund_amount") ? node.get("refund_amount").decimalValue() : fallbackAmount,
                node.path("refund_status").asText("PENDING"),
                node.path("status_description").asText("")
        );
    }

    private String normalizeIndianPhone(String raw) {
        if (raw == null || raw.isBlank()) {
            return "9999999999";
        }
        String digits = raw.replaceAll("[^0-9]", "");
        if (digits.length() > 10) {
            return digits.substring(digits.length() - 10);
        }
        return digits.length() == 10 ? digits : "9999999999";
    }

    private String extractPaymentMethodGroup(JsonNode paymentNode) {
        if (paymentNode.hasNonNull("payment_group")) {
            return paymentNode.get("payment_group").asText();
        }
        JsonNode methodNode = paymentNode.path("payment_method");
        if (methodNode.isObject() && methodNode.fieldNames().hasNext()) {
            return methodNode.fieldNames().next();
        }
        return "upi";
    }

    private String extractUpiChannel(JsonNode paymentNode) {
        JsonNode upiNode = paymentNode.path("payment_method").path("upi");
        if (!upiNode.isMissingNode()) {
            if (upiNode.hasNonNull("channel")) {
                return upiNode.get("channel").asText();
            }
            if (upiNode.hasNonNull("upi_id")) {
                return upiNode.get("upi_id").asText();
            }
        }
        return null;
    }
}
