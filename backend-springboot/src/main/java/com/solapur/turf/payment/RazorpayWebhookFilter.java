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
 * Guards the Razorpay webhook endpoint before it reaches the controller.
 * Relies on mandatory cryptographic HMAC-SHA256 signature presence (verified in PaymentService)
 * rather than brittle static IP allowlists, so Cloudflare Quick Tunnel and reverse proxies work reliably.
 */
@Slf4j
@Component
public class RazorpayWebhookFilter extends OncePerRequestFilter {

    private static final String WEBHOOK_PATH = "/api/payments/webhook";

    @Override
    protected void doFilterInternal(
            @NonNull HttpServletRequest request,
            @NonNull HttpServletResponse response,
            @NonNull FilterChain filterChain) throws ServletException, IOException {

        if (!WEBHOOK_PATH.equals(request.getRequestURI())) {
            filterChain.doFilter(request, response);
            return;
        }

        String signature = request.getHeader("X-Razorpay-Signature");
        if (signature == null || signature.isBlank()) {
            log.warn("SECURITY: Webhook request missing X-Razorpay-Signature header");
            response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
            response.setContentType("application/json");
            response.getWriter().write("{\"error\":\"Missing webhook signature\"}");
            return;
        }

        filterChain.doFilter(request, response);
    }

    @Override
    protected boolean shouldNotFilter(@NonNull HttpServletRequest request) {
        return !WEBHOOK_PATH.equals(request.getRequestURI());
    }
}
