package com.solapur.turf.auth;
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
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Slf4j
@Component
@RequiredArgsConstructor
public class RateLimitingFilter extends OncePerRequestFilter {

    private final TrustedIpResolver trustedIpResolver;

    // Store buckets per IP address
    private final Map<String, Bucket> cache = new ConcurrentHashMap<>();
    private static final int MAX_BUCKETS = 20000;
    private final Bucket overflowBucket = Bucket.builder()
            .addLimit(Bandwidth.builder().capacity(100).refillIntervally(100, Duration.ofMinutes(1)).build())
            .build();

    // Default rate limit: configurable per-IP general API capacity
    @Value("${app.rate-limit.general-per-minute:600}")
    private int defaultCapacity = 600;
    private static final Duration DEFAULT_REFILL_DURATION = Duration.ofMinutes(1);

    // Strict rate limit for auth endpoints: 10 requests per minute
    private static final int AUTH_CAPACITY = 10;
    private static final Duration AUTH_REFILL_DURATION = Duration.ofMinutes(1);

    // Very strict for password reset: 3 requests per hour
    private static final int PASSWORD_RESET_CAPACITY = 3;
    private static final Duration PASSWORD_RESET_REFILL_DURATION = Duration.ofHours(1);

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
    private synchronized Bucket resolveBucket(String clientIp, String requestUri) {
        String category = requestUri.contains("/api/auth/forgot-password") ? "reset"
                : (requestUri.contains("/api/auth/login") || requestUri.contains("/api/auth/register")) ? "auth" : "general";
        String key = clientIp + ":" + category;
        if (!cache.containsKey(key) && cache.size() >= MAX_BUCKETS) {
            return overflowBucket;
        }
        
        return cache.computeIfAbsent(key, k -> {
            // Different rate limits based on endpoint sensitivity
            Bandwidth limit;
            
            if (requestUri.contains("/api/auth/login") ||
                requestUri.contains("/api/auth/register")) {
                // Auth endpoints: 10 requests per minute
                limit = Bandwidth.builder().capacity(AUTH_CAPACITY).refillIntervally(AUTH_CAPACITY, AUTH_REFILL_DURATION).build();
            } else if (requestUri.contains("/api/auth/forgot-password")) {
                // Password reset: 3 requests per hour
                limit = Bandwidth.builder().capacity(PASSWORD_RESET_CAPACITY).refillIntervally(PASSWORD_RESET_CAPACITY, PASSWORD_RESET_REFILL_DURATION).build();
            } else {
                // Default: configurable requests per minute
                limit = Bandwidth.builder().capacity(defaultCapacity).refillIntervally(defaultCapacity, DEFAULT_REFILL_DURATION).build();
            }
            
            return Bucket.builder()
                    .addLimit(limit)
                    .build();
        });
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
