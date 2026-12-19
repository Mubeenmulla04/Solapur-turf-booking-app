package com.solapur.turf.config;

import com.solapur.turf.admin.PlatformSettingsRepository;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.lang.NonNull;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.io.IOException;

@Component
@RequiredArgsConstructor
public class MaintenanceModeInterceptor implements HandlerInterceptor {

    private final PlatformSettingsRepository settingsRepository;

    @Override
    public boolean preHandle(
            @NonNull HttpServletRequest request,
            @NonNull HttpServletResponse response,
            @NonNull Object handler) throws IOException {
        String path = request.getRequestURI();
        if (path.startsWith("/api/auth")
                || path.startsWith("/api/admin")
                || path.startsWith("/api/health")
                || path.startsWith("/actuator")
                || path.startsWith("/swagger-ui")
                || path.startsWith("/v3/api-docs")) {
            return true;
        }

        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.isAuthenticated() && auth.getAuthorities().stream()
                .anyMatch(a -> "ROLE_ADMIN".equals(a.getAuthority()))) {
            return true;
        }

        boolean maintenance = settingsRepository.findAll().stream()
                .findFirst()
                .map(s -> s.isMaintenanceMode())
                .orElse(false);
        if (!maintenance) {
            return true;
        }

        response.setStatus(HttpServletResponse.SC_SERVICE_UNAVAILABLE);
        response.setContentType("application/json");
        response.getWriter().write(
                "{\"success\":false,\"message\":\"Platform is currently undergoing scheduled maintenance. Please try again later.\",\"error\":\"MAINTENANCE_MODE\"}"
        );
        return false;
    }
}
