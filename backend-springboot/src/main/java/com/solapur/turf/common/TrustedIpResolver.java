package com.solapur.turf.common;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Component;

import java.util.Set;

/**
 * Resolves the client IP safely. Only trusts forwarding headers (CF-Connecting-IP, X-Forwarded-For)
 * when the immediate TCP peer is a trusted loopback proxy (e.g. local cloudflared tunnel or nginx).
 */
@Component
public class TrustedIpResolver {

    private static final Set<String> TRUSTED_PROXY_IPS = Set.of(
            "127.0.0.1",
            "0:0:0:0:0:0:0:1",
            "::1"
    );

    public String resolveClientIp(HttpServletRequest request) {
        String remoteAddr = request.getRemoteAddr();
        if (remoteAddr != null && TRUSTED_PROXY_IPS.contains(remoteAddr)) {
            String cfIp = request.getHeader("CF-Connecting-IP");
            if (cfIp != null && !cfIp.isBlank()) {
                return cfIp.trim();
            }
            String xff = request.getHeader("X-Forwarded-For");
            if (xff != null && !xff.isBlank()) {
                return xff.split(",")[0].trim();
            }
        }
        return remoteAddr != null ? remoteAddr : "unknown";
    }
}
