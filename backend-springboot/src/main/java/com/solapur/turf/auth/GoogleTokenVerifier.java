package com.solapur.turf.auth;

public interface GoogleTokenVerifier {
    VerifiedGoogleIdentity verify(String idToken);
}
