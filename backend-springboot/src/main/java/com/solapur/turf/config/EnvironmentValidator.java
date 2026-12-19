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

    @Value("${cashfree.app-id:}")
    private String cashfreeAppId;

    @Value("${cashfree.secret-key:}")
    private String cashfreeSecretKey;

    @Value("${cashfree.webhook-secret:}")
    private String cashfreeWebhookSecret;

    @Value("${cashfree.environment:SANDBOX}")
    private String cashfreeEnvironment;

    @Value("${app.payment.provider:CASHFREE}")
    private String activePaymentProvider;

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
        boolean isDev = isActiveProfile("dev");
        boolean isTest = isActiveProfile("test") || isActiveProfile("pgtest");
        boolean isExplicitDevOrTest = isDev || isTest;
        boolean strictValidation = isProd || !isExplicitDevOrTest;
        boolean isH2 = datasourceUrl != null && datasourceUrl.startsWith("jdbc:h2:");

        if (isBlank(jwtSecret)) {
            errors.add("JWT_SECRET is not set");
        } else if (jwtSecret.length() < 32) {
            errors.add("JWT_SECRET is too short — minimum 32 characters required (64+ recommended)");
        } else if (strictValidation && containsPlaceholder(jwtSecret)) {
            errors.add("JWT_SECRET holds a development or placeholder value outside dev/test profiles");
        }

        if (isBlank(razorpayKeyId)) {
            errors.add("RAZORPAY_KEY_ID is not set");
        }
        if (isBlank(razorpayKeySecret)) {
            errors.add("RAZORPAY_KEY_SECRET is not set");
        }
        if (strictValidation && isBlank(razorpayWebhookSecret)) {
            errors.add("RAZORPAY_WEBHOOK_SECRET is required outside dev/test profiles");
        } else if (strictValidation && containsPlaceholder(razorpayWebhookSecret)) {
            errors.add("RAZORPAY_WEBHOOK_SECRET holds a placeholder value outside dev/test profiles");
        }

        if (!isBlank(razorpayKeyId) && razorpayKeyId.startsWith("rzp_test_")) {
            if (strictValidation) {
                errors.add("RAZORPAY_KEY_ID is a TEST key — active non-dev/test profile requires live keys (rzp_live_...)");
            } else if (!isTest) {
                warnings.add("Using Razorpay TEST keys — do not use live payment credentials in dev/demo");
            }
        }

        if ("CASHFREE".equalsIgnoreCase(activePaymentProvider)) {
            if (CashfreeConfig.isBlankOrPlaceholder(cashfreeAppId) || CashfreeConfig.isBlankOrPlaceholder(cashfreeSecretKey)) {
                if (strictValidation) {
                    errors.add("CASHFREE_APP_ID and CASHFREE_SECRET_KEY must be configured with non-placeholder values outside dev/test profiles");
                } else if (!isTest) {
                    warnings.add("Cashfree Sandbox credentials not configured yet — running local deterministic Sandbox simulation mode");
                }
            }
            if (strictValidation && !"PRODUCTION".equalsIgnoreCase(cashfreeEnvironment) && !"PROD".equalsIgnoreCase(cashfreeEnvironment)) {
                errors.add("CASHFREE_ENVIRONMENT must be PRODUCTION outside dev/test profiles");
            } else if (!strictValidation && !isTest && ("PRODUCTION".equalsIgnoreCase(cashfreeEnvironment) || "PROD".equalsIgnoreCase(cashfreeEnvironment))) {
                errors.add("CASHFREE_ENVIRONMENT=PRODUCTION is forbidden in dev profile");
            }
            if (strictValidation && CashfreeConfig.isBlankOrPlaceholder(cashfreeWebhookSecret) && CashfreeConfig.isBlankOrPlaceholder(cashfreeSecretKey)) {
                errors.add("CASHFREE_WEBHOOK_SECRET or CASHFREE_SECRET_KEY is required outside dev/test profiles");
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
                || datasourcePassword.equalsIgnoreCase("postgres")
                || containsPlaceholder(datasourcePassword))) {
            if (strictValidation) {
                errors.add("DB_PASSWORD uses a trivially weak or placeholder value outside dev/test profiles");
            } else if (!isTest) {
                warnings.add("DB_PASSWORD uses a local dev default — do not reuse outside local development");
            }
        }

        if (strictValidation) {
            if (isBlank(mailUsername) || isBlank(mailPassword)) {
                errors.add("Mail credentials are required outside dev/test profiles");
            } else if (containsPlaceholder(mailPassword)) {
                errors.add("SPRING_MAIL_PASSWORD still holds a placeholder value");
            }
        }

        if (isBlank(allowedOrigins)) {
            errors.add("ALLOWED_ORIGINS is not set");
        } else if (allowedOrigins.trim().equals("*")) {
            if (strictValidation) {
                errors.add("ALLOWED_ORIGINS='*' is forbidden outside dev/test profiles");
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
            if (strictValidation || (cloudflareTunnelActive && testEndpointsEnabled)) {
                throw new IllegalStateException("Application startup aborted due to environment configuration errors.");
            }
        } else {
            log.info("=== Environment validation passed ({} warning(s)) ===", warnings.size());
        }
    }

    private boolean containsPlaceholder(String value) {
        if (value == null) {
            return false;
        }
        String lower = value.toLowerCase();
        return lower.contains("change-me")
                || lower.contains("change_me")
                || lower.contains("your-")
                || lower.contains("your_")
                || lower.contains("dev-only")
                || lower.contains("dev_only")
                || lower.contains("placeholder");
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
