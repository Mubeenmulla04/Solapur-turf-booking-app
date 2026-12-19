package com.solapur.turf.auth;

import lombok.Builder;
import lombok.Data;

@Data
@Builder
public class OtpRequestResponse {
    private String channel;         // EMAIL or PHONE
    private String maskedTarget;    // e.g. cu***@solapur.com or +91 ******0003
    private long expiresInSeconds;
    private long resendCooldownSeconds;
    private String message;
    /** Populated strictly in dev profile when app.auth.dev-otp-preview=true; always null in prod. */
    private String devOtpHint;
}
