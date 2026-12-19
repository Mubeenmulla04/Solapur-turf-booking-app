package com.solapur.turf.payment;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

/**
 * Guards the Cashfree webhook endpoint before it reaches the controller.
 * Validates presence of mandatory cryptographic headers ({@code x-webhook-signature}
 * and {@code x-webhook-timestamp}); cryptographic HMAC-SHA256 verification and
 * replay timestamp tolerance are enforced in {@link CashfreePaymentService}.
 */
@Slf4j
@Component
public class CashfreeWebhookFilter extends OncePerRequestFilter {

    private static final String CASHFREE_WEBHOOK_PATH = "/api/payments/cashfree/webhook";

    @Override
    protected void doFilterInternal(
            @NonNull HttpServletRequest request,
            @NonNull HttpServletResponse response,
            @NonNull FilterChain filterChain) throws ServletException, IOException {

        if (!CASHFREE_WEBHOOK_PATH.equals(request.getRequestURI())) {
            filterChain.doFilter(request, response);
            return;
        }

        String signature = request.getHeader("x-webhook-signature");
        String timestamp = request.getHeader("x-webhook-timestamp");
        if (signature == null || signature.isBlank() || timestamp == null || timestamp.isBlank()) {
            log.warn("SECURITY: Cashfree webhook missing x-webhook-signature or x-webhook-timestamp header");
            response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
            response.setContentType("application/json");
            response.getWriter().write("{\"success\":false,\"error\":\"Missing webhook signature headers\"}");
            return;
        }

        filterChain.doFilter(request, response);
    }

    @Override
    protected boolean shouldNotFilter(@NonNull HttpServletRequest request) {
        return !CASHFREE_WEBHOOK_PATH.equals(request.getRequestURI());
    }
}
