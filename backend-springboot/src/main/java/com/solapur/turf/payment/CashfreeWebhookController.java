package com.solapur.turf.payment;

import com.solapur.turf.common.ApiResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/payments/cashfree")
@RequiredArgsConstructor
public class CashfreeWebhookController {

    private final CashfreePaymentService cashfreePaymentService;

    @PostMapping("/webhook")
    public ResponseEntity<ApiResponse<Map<String, Object>>> handleWebhook(
            @RequestHeader("x-webhook-signature") String signature,
            @RequestHeader("x-webhook-timestamp") String timestamp,
            @RequestBody byte[] rawBody) {
        Map<String, Object> result = cashfreePaymentService.handleWebhook(signature, timestamp, rawBody);
        return ResponseEntity.ok(ApiResponse.success(result, "Cashfree webhook processed"));
    }
}
