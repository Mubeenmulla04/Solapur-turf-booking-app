package com.solapur.turf.auth;
import com.github.benmanes.caffeine.cache.Cache;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.solapur.turf.common.TrustedIpResolver;
import io.github.bucket4j.Bandwidth;
import io.github.bucket4j.Bucket;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.time.Duration;

@Slf4j
@Component
@RequiredArgsConstructor
public class RateLimitingFilter extends OncePerRequestFilter {

    private final TrustedIpResolver trustedIpResolver;

    // Bounded per-IP/category token buckets with automatic idle eviction (no global lock)
    private final Cache<String, Bucket> cache = Caffeine.newBuilder()
            .maximumSize(20_000)
            .expireAfterAccess(Duration.ofHours(2))
            .build();

    // Default rate limit: configurable per-IP general API capacity
    @Value("${app.rate-limit.general-per-minute:600}")
    private int defaultCapacity = 600;
    private static final Duration DEFAULT_REFILL_DURATION = Duration.ofMinutes(1);

    // Strict rate limit for auth endpoints: configurable, defaults to 10 requests per minute
    @Value("${app.rate-limit.auth-per-minute:10}")
    private int authCapacity = 10;
    private static final Duration AUTH_REFILL_DURATION = Duration.ofMinutes(1);

    @Value("${app.rate-limit.otp-per-15m:15}")
    private int otpRequestCapacity = 15;
    private static final Duration OTP_REQUEST_REFILL_DURATION = Duration.ofMinutes(15);

    // Password reset request: 5 requests per hour; OTP submit verification: 15 requests per 15 minutes
    private static final int PASSWORD_RESET_REQUEST_CAPACITY = 5;
    private static final Duration PASSWORD_RESET_REQUEST_DURATION = Duration.ofHours(1);
    private static final int PASSWORD_RESET_SUBMIT_CAPACITY = 15;
    private static final Duration PASSWORD_RESET_SUBMIT_DURATION = Duration.ofMinutes(15);

    @Override
    protected void doFilterInternal(
            @NonNull HttpServletRequest request,
            @NonNull HttpServletResponse response,
            @NonNull FilterChain filterChain) throws ServletException, IOException {

        String clientIp = getClientIp(request);
        String requestUri = request.getRequestURI();
        
        // Get or create bucket for this IP
        Bucket bucket = resolveBucket(clientIp, requestUri);

        // Try to consume 1 token
        if (bucket.tryConsume(1)) {
            // Request allowed
            filterChain.doFilter(request, response);
        } else {
            // Rate limit exceeded
            log.warn("Rate limit exceeded for IP: {} on endpoint: {}", clientIp, requestUri);
            response.setStatus(429); // Too Many Requests
            response.setContentType("application/json");
            response.getWriter().write(
                "{\"success\":false,\"message\":\"Too many requests. Please try again later.\",\"error\":\"RATE_LIMIT_EXCEEDED\"}"
            );
        }
    }

    /**
     * Resolve or create a bucket for the given IP and endpoint
     */
    private Bucket resolveBucket(String clientIp, String requestUri) {
        String category = requestUri.contains("/api/auth/forgot-password/request") ? "reset_request"
                : requestUri.contains("/api/auth/otp/request") ? "otp_request"
                : requestUri.contains("/api/auth/forgot-password/reset") ? "reset_submit"
                : requestUri.contains("/api/auth/forgot-password") ? "reset"
                : (requestUri.contains("/api/auth/login")
                        || requestUri.contains("/api/auth/register")
                        || requestUri.contains("/api/auth/otp/verify")
                        || requestUri.contains("/api/auth/google")
                        || requestUri.contains("/api/auth/complete-signup")) ? "auth" : "general";
        String key = clientIp + ":" + category;
        return cache.get(key, k -> createBucket(category));
    }

    private Bucket createBucket(String category) {
        Bandwidth limit;
        if ("auth".equals(category)) {
            limit = Bandwidth.builder().capacity(authCapacity).refillIntervally(authCapacity, AUTH_REFILL_DURATION).build();
        } else if ("otp_request".equals(category)) {
            limit = Bandwidth.builder().capacity(otpRequestCapacity).refillIntervally(otpRequestCapacity, OTP_REQUEST_REFILL_DURATION).build();
        } else if ("reset_request".equals(category) || "reset".equals(category)) {
            limit = Bandwidth.builder().capacity(PASSWORD_RESET_REQUEST_CAPACITY).refillIntervally(PASSWORD_RESET_REQUEST_CAPACITY, PASSWORD_RESET_REQUEST_DURATION).build();
        } else if ("reset_submit".equals(category)) {
            limit = Bandwidth.builder().capacity(PASSWORD_RESET_SUBMIT_CAPACITY).refillIntervally(PASSWORD_RESET_SUBMIT_CAPACITY, PASSWORD_RESET_SUBMIT_DURATION).build();
        } else {
            limit = Bandwidth.builder().capacity(defaultCapacity).refillIntervally(defaultCapacity, DEFAULT_REFILL_DURATION).build();
        }
        return Bucket.builder().addLimit(limit).build();
    }

    /**
     * Extract client IP address from request, considering proxies
     */
    private String getClientIp(HttpServletRequest request) {
        return trustedIpResolver.resolveClientIp(request);
    }

    /**
     * Skip rate limiting for static resources
     */
    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }
        String path = request.getRequestURI();
        return path.equals("/api/health") ||
               path.startsWith("/actuator/health") ||
               path.startsWith("/static/") ||
               path.startsWith("/css/") ||
               path.startsWith("/js/") ||
               path.startsWith("/images/") ||
               path.startsWith("/api/files/turfs/") ||
               path.startsWith("/uploads/") ||
               path.startsWith("/swagger-ui/") ||
               path.startsWith("/v3/api-docs/");
    }
}
