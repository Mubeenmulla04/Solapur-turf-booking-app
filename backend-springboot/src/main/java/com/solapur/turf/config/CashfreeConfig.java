package com.solapur.turf.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

@Configuration
@ConfigurationProperties(prefix = "cashfree")
@Getter
@Setter
public class CashfreeConfig {

    private String appId = "";
    private String secretKey = "";
    private String apiVersion = "2025-01-01";
    private String environment = "SANDBOX";
    private String webhookSecret = "";
    private String baseUrl = "https://sandbox.cashfree.com";
    private String notifyUrl = "";
    private int connectTimeoutMs = 10000;
    private int readTimeoutMs = 15000;

    public boolean isProductionEnvironment() {
        return "PRODUCTION".equalsIgnoreCase(environment) || "PROD".equalsIgnoreCase(environment);
    }

    public String resolvedBaseUrl() {
        if (baseUrl != null && !baseUrl.isBlank()) {
            String trimmed = baseUrl.trim();
            return trimmed.endsWith("/") ? trimmed.substring(0, trimmed.length() - 1) : trimmed;
        }
        return isProductionEnvironment()
                ? "https://api.cashfree.com"
                : "https://sandbox.cashfree.com";
    }

    /**
     * Cashfree signs PG webhooks with Client Secret by default, or dedicated webhook secret if configured.
     */
    public String effectiveWebhookSecret() {
        if (webhookSecret != null && !webhookSecret.isBlank()) {
            return webhookSecret.trim();
        }
        return secretKey != null ? secretKey.trim() : "";
    }

    public boolean hasRealCredentials() {
        return !isBlankOrPlaceholder(appId) && !isBlankOrPlaceholder(secretKey);
    }

    public static boolean isBlankOrPlaceholder(String value) {
        if (value == null || value.isBlank()) {
            return true;
        }
        String lower = value.trim().toLowerCase();
        return lower.contains("placeholder")
                || lower.contains("dummy")
                || lower.contains("replace_with")
                || lower.contains("change-me")
                || lower.contains("change_me")
                || lower.contains("your-")
                || lower.contains("your_");
    }

    @Bean("cashfreeRestClient")
    public RestClient cashfreeRestClient() {
        SimpleClientHttpRequestFactory requestFactory = new SimpleClientHttpRequestFactory();
        requestFactory.setConnectTimeout(Math.max(1000, connectTimeoutMs));
        requestFactory.setReadTimeout(Math.max(2000, readTimeoutMs));
        return RestClient.builder()
                .requestFactory(requestFactory)
                .baseUrl(resolvedBaseUrl())
                .build();
    }
}
