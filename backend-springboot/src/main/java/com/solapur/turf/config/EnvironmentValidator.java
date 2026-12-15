package com.solapur.turf.config;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

@Slf4j
@Component
public class EnvironmentValidator {

    @Value("${jwt.secret:}")
    private String jwtSecret;

    @Value("${razorpay.key.id:}")
    private String razorpayKeyId;

    @Value("${razorpay.key.secret:}")
    private String razorpayKeySecret;

    @Value("${razorpay.webhook.secret:}")
    private String razorpayWebhookSecret;

    @Value("${spring.mail.username:}")
    private String mailUsername;

    @Value("${spring.mail.password:}")
    private String mailPassword;

    @Value("${spring.datasource.url:}")
    private String datasourceUrl;

    @Value("${spring.datasource.username:}")
    private String datasourceUsername;

    @Value("${spring.datasource.password:}")
    private String datasourcePassword;

    @Value("${spring.web.cors.allowed-origins:}")
    private String allowedOrigins;

    @Value("${app.cloudflare-tunnel-active:false}")
    private boolean cloudflareTunnelActive;

    @Value("${app.test-endpoints.enabled:false}")
    private boolean testEndpointsEnabled;

    private final Environment environment;

    public EnvironmentValidator(Environment environment) {
        this.environment = environment;
    }

    @EventListener(ApplicationReadyEvent.class)
    public void validateOnStartup() {
        List<String> errors = new ArrayList<>();
        List<String> warnings = new ArrayList<>();

        boolean isProd = isActiveProfile("prod") || isActiveProfile("production");
        boolean isTest = isActiveProfile("test");
        boolean isH2 = datasourceUrl != null && datasourceUrl.startsWith("jdbc:h2:");

        if (isBlank(jwtSecret)) {
            errors.add("JWT_SECRET is not set");
        } else if (jwtSecret.length() < 32) {
            errors.add("JWT_SECRET is too short — minimum 32 characters required (64+ recommended)");
        } else if (isProd && (jwtSecret.contains("CHANGE-ME") || jwtSecret.contains("your-") || jwtSecret.contains("dev-only"))) {
            errors.add("JWT_SECRET holds a development or placeholder value in production");
        }

        if (isBlank(razorpayKeyId)) {
            errors.add("RAZORPAY_KEY_ID is not set");
        }
        if (isBlank(razorpayKeySecret)) {
            errors.add("RAZORPAY_KEY_SECRET is not set");
        }
        if (isProd && isBlank(razorpayWebhookSecret)) {
            errors.add("RAZORPAY_WEBHOOK_SECRET is required in production");
        }

        if (!isBlank(razorpayKeyId) && razorpayKeyId.startsWith("rzp_test_")) {
            if (isProd) {
                errors.add("RAZORPAY_KEY_ID is a TEST key — production profile requires live keys (rzp_live_...)");
            } else if (!isTest) {
                warnings.add("Using Razorpay TEST keys — do not use live payment credentials in dev/demo");
            }
        }

        if (isBlank(datasourceUrl)) {
            errors.add("DB_URL is not set");
        }
        if (isBlank(datasourceUsername)) {
            errors.add("DB_USERNAME is not set");
        }
        if (!isH2 && isBlank(datasourcePassword)) {
            errors.add("DB_PASSWORD is not set");
        } else if (!isBlank(datasourcePassword) && (datasourcePassword.equalsIgnoreCase("root")
                || datasourcePassword.equalsIgnoreCase("password")
                || datasourcePassword.equalsIgnoreCase("postgres"))) {
            if (isProd) {
                errors.add("DB_PASSWORD uses a trivially weak value in production");
            } else if (!isTest) {
                warnings.add("DB_PASSWORD uses a local dev default — do not reuse outside local development");
            }
        }

        if (isProd) {
            if (isBlank(mailUsername) || isBlank(mailPassword)) {
                errors.add("Mail credentials are required in production");
            } else if (mailPassword.contains("your_") || mailPassword.contains("YOUR_")) {
                errors.add("SPRING_MAIL_PASSWORD still holds a placeholder value");
            }
        }

        if (isBlank(allowedOrigins)) {
            errors.add("ALLOWED_ORIGINS is not set");
        } else if (allowedOrigins.trim().equals("*")) {
            if (isProd) {
                errors.add("ALLOWED_ORIGINS='*' is forbidden in production");
            } else {
                warnings.add("ALLOWED_ORIGINS is '*' — restrict to explicit origins in production");
            }
        }

        if (cloudflareTunnelActive && testEndpointsEnabled) {
            errors.add("TEST_ENDPOINTS_ENABLED must be false when exposed via Cloudflare Tunnel");
        }

        if (!warnings.isEmpty()) {
            log.warn("=== ENVIRONMENT WARNINGS ({}) ===", warnings.size());
            warnings.forEach(w -> log.warn("  [WARN]  {}", w));
        }

        if (!errors.isEmpty()) {
            log.error("=== ENVIRONMENT VALIDATION FAILED ({} error(s)) ===", errors.size());
            errors.forEach(e -> log.error("  [ERROR] {}", e));
            if (isProd || (cloudflareTunnelActive && testEndpointsEnabled)) {
                throw new IllegalStateException("Application startup aborted due to environment configuration errors.");
            }
        } else {
            log.info("=== Environment validation passed ({} warning(s)) ===", warnings.size());
        }
    }

    private boolean isBlank(String value) {
        return value == null || value.isBlank();
    }

    private boolean isActiveProfile(String profile) {
        for (String p : environment.getActiveProfiles()) {
            if (p.equalsIgnoreCase(profile)) return true;
        }
        return false;
    }
}
