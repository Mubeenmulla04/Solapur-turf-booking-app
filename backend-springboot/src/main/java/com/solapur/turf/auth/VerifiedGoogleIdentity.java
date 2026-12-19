package com.solapur.turf.auth;

import lombok.Builder;
import lombok.Value;

@Value
@Builder
public class VerifiedGoogleIdentity {
    String subject;
    String email;
    boolean emailVerified;
    String fullName;
    String pictureUrl;
}
