package com.solapur.turf.config;

import com.solapur.turf.auth.CustomUserDetailsService;
import com.solapur.turf.auth.JwtAuthenticationFilter;
import com.solapur.turf.auth.RateLimitingFilter;
import com.solapur.turf.auth.SecurityHeadersFilter;
import com.solapur.turf.payment.CashfreeWebhookFilter;
import com.solapur.turf.payment.RazorpayWebhookFilter;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.config.annotation.authentication.configuration.AuthenticationConfiguration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.Arrays;
import java.util.List;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity(prePostEnabled = true)
@RequiredArgsConstructor
public class SecurityConfig {

    private final CustomUserDetailsService userDetailsService;
    private final JwtAuthenticationFilter jwtAuthenticationFilter;
    private final RateLimitingFilter rateLimitingFilter;
    private final SecurityHeadersFilter securityHeadersFilter;
    private final RazorpayWebhookFilter razorpayWebhookFilter;
    private final CashfreeWebhookFilter cashfreeWebhookFilter;

    @Value("${spring.web.cors.allowed-origins:http://localhost:3000,http://localhost:8080}")
    private String allowedOrigins;

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
            .cors(cors -> cors.configurationSource(corsConfigurationSource()))
            .csrf(csrf -> csrf.disable())
            .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .exceptionHandling(ex -> ex
                .authenticationEntryPoint((request, response, authException) -> {
                    response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
                    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                    response.getWriter().write("{\"success\":false,\"message\":\"Authentication required\"}");
                })
                .accessDeniedHandler((request, response, accessDeniedException) -> {
                    response.setStatus(HttpServletResponse.SC_FORBIDDEN);
                    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                    response.getWriter().write("{\"success\":false,\"message\":\"Access denied\"}");
                })
            )
            .userDetailsService(userDetailsService)
            .authorizeHttpRequests(authz -> authz
                // Public auth endpoints
                .requestMatchers(HttpMethod.POST, "/api/auth/register").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/owner-documents").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/login").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/otp/**").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/google").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/complete-signup").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/refresh").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/forgot-password/**").permitAll()
                // Authenticated auth endpoints
                .requestMatchers(HttpMethod.POST, "/api/auth/logout").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/auth/me").authenticated()
                .requestMatchers(HttpMethod.POST, "/api/auth/change-password").authenticated()
                // Public discovery & health
                .requestMatchers("/api/turfs/owner/**").hasRole("OWNER")
                .requestMatchers(HttpMethod.GET, "/api/turfs/**").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/tournaments/**").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/slots/**").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/reviews/**").permitAll()
                .requestMatchers("/api/health", "/actuator/health", "/actuator/info").permitAll()
                .requestMatchers("/api/public/**").permitAll()
                // Webhook endpoints (authenticated by mandatory HMAC signatures)
                .requestMatchers(HttpMethod.POST, "/api/payments/webhook").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/payments/cashfree/webhook").permitAll()
                // File access: turf & avatar images public; verification documents restricted
                .requestMatchers(HttpMethod.GET, "/api/files/turfs/**").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/files/avatars/**").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/files/documents/**").hasAnyRole("OWNER", "ADMIN")
                // OpenAPI docs (disabled in prod via springdoc properties)
                .requestMatchers("/swagger-ui/**", "/v3/api-docs/**").permitAll()
                // Admin endpoints (includes any dev test endpoints when enabled)
                .requestMatchers("/api/admin/**").hasRole("ADMIN")
                .requestMatchers("/api/test/**").hasRole("ADMIN")
                // Owner endpoints
                .requestMatchers("/api/owners/**").hasRole("OWNER")
                .requestMatchers("/api/owner/slots/**").hasRole("OWNER")
                .requestMatchers(HttpMethod.POST, "/api/turfs").hasRole("OWNER")
                .requestMatchers(HttpMethod.PUT, "/api/turfs/**").hasRole("OWNER")
                .requestMatchers(HttpMethod.DELETE, "/api/turfs/**").hasRole("OWNER")
                .requestMatchers(HttpMethod.PATCH, "/api/turfs/**").hasRole("OWNER")
                .requestMatchers("/api/availability-slots/**").hasRole("OWNER")
                .requestMatchers("/api/settlement/owner").hasRole("OWNER")
                .requestMatchers("/api/settlement/**", "/api/settlements/**").hasRole("ADMIN")
                // Authenticated endpoints
                .requestMatchers("/api/users/me", "/api/users/me/**").authenticated()
                .requestMatchers("/api/bookings/**").authenticated()
                .requestMatchers("/api/payments/**").authenticated()
                .requestMatchers("/api/teams/**").authenticated()
                .requestMatchers("/api/refunds/**").authenticated()
                .requestMatchers("/api/wallets/**", "/api/wallet/**").authenticated()
                .anyRequest().authenticated()
            )
            .addFilterBefore(rateLimitingFilter, UsernamePasswordAuthenticationFilter.class)
            .addFilterBefore(jwtAuthenticationFilter, UsernamePasswordAuthenticationFilter.class)
            .addFilterBefore(securityHeadersFilter, RateLimitingFilter.class)
            .addFilterBefore(razorpayWebhookFilter, SecurityHeadersFilter.class)
            .addFilterBefore(cashfreeWebhookFilter, SecurityHeadersFilter.class);

        return http.build();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration configuration = new CorsConfiguration();
        List<String> origins = Arrays.stream(allowedOrigins.split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .toList();

        if (origins.contains("*")) {
            configuration.setAllowedOriginPatterns(List.of("*"));
        } else {
            configuration.setAllowedOrigins(origins);
        }

        configuration.setAllowedMethods(Arrays.asList("GET", "POST", "PUT", "DELETE", "PATCH", "OPTIONS"));
        configuration.setAllowedHeaders(Arrays.asList(
                "Authorization",
                "Content-Type",
                "Accept",
                "X-Requested-With",
                "Cache-Control",
                "Idempotency-Key",
                "X-Request-Id",
                "x-webhook-signature",
                "x-webhook-timestamp"
        ));
        configuration.setExposedHeaders(Arrays.asList("Authorization", "Content-Type", "X-Request-Id"));
        configuration.setAllowCredentials(true);
        configuration.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", configuration);
        return source;
    }

    @Bean
    public AuthenticationManager authenticationManager(AuthenticationConfiguration config) throws Exception {
        return config.getAuthenticationManager();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }
}
