package com.solapur.turf.auth;

import com.solapur.turf.common.TimeProvider;
import lombok.RequiredArgsConstructor;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.time.LocalDateTime;
import java.util.HexFormat;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Persistent JWT revocation blacklist backed by PostgreSQL (revoked_access_tokens)
 * with an in-memory fast-path cache so logouts survive backend restarts.
 */
@Service
@RequiredArgsConstructor
public class TokenBlacklistService {

    private final RevokedAccessTokenRepository revokedAccessTokenRepository;
    private final JwtService jwtService;
    private final TimeProvider timeProvider;

    private final Map<String, Long> memoryCache = new ConcurrentHashMap<>();

    @Transactional
    public void blacklist(String token, long expiryEpochMillis) {
        if (token == null || token.isBlank()) return;
        String key = resolveTokenKey(token);
        memoryCache.put(key, expiryEpochMillis);

        LocalDateTime expiresAt = LocalDateTime.ofInstant(
                Instant.ofEpochMilli(expiryEpochMillis), timeProvider.zoneId());
        if (!revokedAccessTokenRepository.existsById(key)) {
            revokedAccessTokenRepository.save(RevokedAccessToken.builder()
                    .tokenId(key)
                    .expiresAt(expiresAt)
                    .createdAt(timeProvider.nowDateTime())
                    .build());
        }
    }

    public boolean isBlacklisted(String token) {
        if (token == null || token.isBlank()) return false;
        String key = resolveTokenKey(token);
        Long expiry = memoryCache.get(key);
        if (expiry != null) {
            if (Instant.now().toEpochMilli() > expiry) {
                memoryCache.remove(key);
                return false;
            }
            return true;
        }
        return revokedAccessTokenRepository.existsById(key);
    }

    @Scheduled(fixedRate = 3_600_000)
    @Transactional
    public void evictExpiredTokens() {
        long nowMs = Instant.now().toEpochMilli();
        memoryCache.entrySet().removeIf(e -> e.getValue() < nowMs);
        revokedAccessTokenRepository.deleteExpiredBefore(timeProvider.nowDateTime());
    }

    private String resolveTokenKey(String token) {
        try {
            String jti = jwtService.extractTokenId(token);
            if (jti != null && !jti.isBlank()) {
                return jti.length() <= 64 ? jti : sha256Hex(jti).substring(0, 64);
            }
        } catch (Exception ignored) {
            // Fall back to token hash when JTI is unavailable
        }
        return sha256Hex(token).substring(0, 64);
    }

    public static String sha256Hex(String value) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }
}
