package com.solapur.turf.auth;

import com.google.api.client.googleapis.auth.oauth2.GoogleIdToken;
import com.google.api.client.googleapis.auth.oauth2.GoogleIdTokenVerifier;
import com.google.api.client.http.javanet.NetHttpTransport;
import com.google.api.client.json.gson.GsonFactory;
import com.solapur.turf.common.ApiException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.List;

@Slf4j
@Component
public class DefaultGoogleTokenVerifier implements GoogleTokenVerifier {

    private final List<String> allowedClientIds;

    public DefaultGoogleTokenVerifier(
            @Value("${app.google.client-ids:}") String clientIdsRaw) {
        this.allowedClientIds = Arrays.stream((clientIdsRaw == null ? "" : clientIdsRaw).split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .toList();
    }

    @Override
    public VerifiedGoogleIdentity verify(String rawIdToken) {
        if (rawIdToken == null || rawIdToken.isBlank()) {
            throw new ApiException("Google ID token is required", HttpStatus.BAD_REQUEST);
        }

        try {
            GoogleIdTokenVerifier.Builder builder = new GoogleIdTokenVerifier.Builder(
                    new NetHttpTransport(),
                    GsonFactory.getDefaultInstance());
            if (!allowedClientIds.isEmpty()) {
                builder.setAudience(allowedClientIds);
            }
            GoogleIdTokenVerifier verifier = builder.build();
            GoogleIdToken idToken = verifier.verify(rawIdToken.trim());
            if (idToken == null || idToken.getPayload() == null) {
                throw new ApiException("Invalid or expired Google sign-in token", HttpStatus.UNAUTHORIZED);
            }

            GoogleIdToken.Payload payload = idToken.getPayload();
            String email = payload.getEmail();
            Boolean emailVerified = payload.getEmailVerified();
            if (email == null || email.isBlank() || !Boolean.TRUE.equals(emailVerified)) {
                throw new ApiException("Google account email must be verified", HttpStatus.UNAUTHORIZED);
            }

            Object nameObj = payload.get("name");
            Object picObj = payload.get("picture");
            String fullName = nameObj != null && !nameObj.toString().isBlank()
                    ? nameObj.toString().trim()
                    : email.substring(0, email.indexOf('@'));

            return VerifiedGoogleIdentity.builder()
                    .subject(payload.getSubject())
                    .email(email.trim().toLowerCase())
                    .emailVerified(true)
                    .fullName(fullName)
                    .pictureUrl(picObj != null ? picObj.toString() : null)
                    .build();
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.warn("Google ID token verification failed: {}", e.getMessage());
            throw new ApiException("Unable to verify Google sign-in token", HttpStatus.UNAUTHORIZED);
        }
    }
}
