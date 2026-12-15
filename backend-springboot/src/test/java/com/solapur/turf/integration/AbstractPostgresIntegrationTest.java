package com.solapur.turf.integration;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.razorpay.Order;
import com.razorpay.OrderClient;
import com.razorpay.Payment;
import com.razorpay.PaymentClient;
import com.razorpay.RazorpayClient;
import com.razorpay.Refund;
import com.razorpay.RefundClient;
import com.solapur.turf.notification.EmailService;
import org.json.JSONObject;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("pgtest")
public abstract class AbstractPostgresIntegrationTest {

    protected static final String TEST_KEY_SECRET = "dummy_secret";
    protected static final String TEST_WEBHOOK_SECRET = "dummy_webhook_secret";

    @Autowired
    protected MockMvc mockMvc;

    @Autowired
    protected ObjectMapper objectMapper;

    @MockitoBean
    protected RazorpayClient razorpayClient;

    @MockitoBean
    protected EmailService emailService;

    protected OrderClient orderClient;
    protected PaymentClient paymentClient;
    protected RefundClient refundClient;

    private final AtomicInteger seq = new AtomicInteger(1);

    @BeforeEach
    void initRazorpayStubs() throws Exception {
        orderClient = mock(OrderClient.class);
        paymentClient = mock(PaymentClient.class);
        refundClient = mock(RefundClient.class);
        razorpayClient.orders = orderClient;
        razorpayClient.payments = paymentClient;
        razorpayClient.refunds = refundClient;

        when(orderClient.create(any(JSONObject.class))).thenAnswer(inv -> {
            JSONObject req = inv.getArgument(0);
            String id = "order_pg_" + UUID.randomUUID().toString().substring(0, 10) + "_" + seq.getAndIncrement();
            JSONObject out = new JSONObject();
            out.put("id", id);
            out.put("currency", req.optString("currency", "INR"));
            out.put("amount", req.optInt("amount", 0));
            out.put("status", "created");
            return new Order(out);
        });

        when(paymentClient.refund(anyString(), any(JSONObject.class))).thenAnswer(inv -> {
            String payId = inv.getArgument(0);
            JSONObject req = inv.getArgument(1);
            JSONObject out = new JSONObject();
            out.put("id", "rfnd_pg_" + UUID.randomUUID().toString().substring(0, 10));
            out.put("payment_id", payId);
            out.put("amount", req.optInt("amount", 0));
            out.put("currency", "INR");
            out.put("status", "processed");
            return new Refund(out);
        });
    }

    protected void stubCapturedPayment(String orderId, String paymentId, int amountPaise) throws Exception {
        JSONObject pJson = new JSONObject();
        pJson.put("id", paymentId);
        pJson.put("order_id", orderId);
        pJson.put("status", "captured");
        pJson.put("currency", "INR");
        pJson.put("amount", amountPaise);
        Payment payment = new Payment(pJson);
        when(paymentClient.fetch(paymentId)).thenReturn(payment);
        when(orderClient.fetchPayments(orderId)).thenReturn(List.of(payment));
    }

    protected static String razorpayPaymentSignature(String orderId, String paymentId) {
        return hmacSha256Hex(orderId + "|" + paymentId, TEST_KEY_SECRET);
    }

    protected static String razorpayWebhookSignature(String rawPayload) {
        return hmacSha256Hex(rawPayload, TEST_WEBHOOK_SECRET);
    }

    protected static String hmacSha256Hex(String data, String secret) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] raw = mac.doFinal(data.getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder(raw.length * 2);
            for (byte b : raw) {
                hex.append(String.format("%02x", b));
            }
            return hex.toString();
        } catch (Exception e) {
            throw new IllegalStateException("Failed to sign payload", e);
        }
    }
}
