package com.solapur.turf.payment;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Service
public class PaymentProviderService {

    @Value("${app.payment.provider:CASHFREE}")
    private String configuredProvider;

    public PaymentGatewayProvider getActiveProvider() {
        return resolveProvider(configuredProvider);
    }

    public boolean isCashfreeActive() {
        return getActiveProvider() == PaymentGatewayProvider.CASHFREE;
    }

    public PaymentGatewayProvider resolveProvider(String requestedProvider) {
        if (requestedProvider != null && !requestedProvider.isBlank()) {
            try {
                return PaymentGatewayProvider.valueOf(requestedProvider.trim().toUpperCase());
            } catch (IllegalArgumentException ignored) {
                return getActiveProvider();
            }
        }
        return "RAZORPAY".equalsIgnoreCase(configuredProvider)
                ? PaymentGatewayProvider.RAZORPAY
                : PaymentGatewayProvider.CASHFREE;
    }
}
