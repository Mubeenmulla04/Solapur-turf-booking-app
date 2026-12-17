package com.solapur.turf.auth;

import com.solapur.turf.common.TrustedIpResolver;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class RateLimitingFilterTest {

    @Test
    void defaultAuthRateLimitAllowsTenRequestsAndBlocksEleventhWith429() throws Exception {
        RateLimitingFilter filter = new RateLimitingFilter(new TrustedIpResolver());

        for (int i = 0; i < 10; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("POST", "/api/auth/login");
            req.setRemoteAddr("198.51.100.10");
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, new MockFilterChain());
            assertEquals(200, res.getStatus(), "Request " + (i + 1) + " should be permitted");
        }

        MockHttpServletRequest blockedReq = new MockHttpServletRequest("POST", "/api/auth/login");
        blockedReq.setRemoteAddr("198.51.100.10");
        MockHttpServletResponse blockedRes = new MockHttpServletResponse();
        filter.doFilter(blockedReq, blockedRes, new MockFilterChain());

        assertEquals(429, blockedRes.getStatus());
        assertTrue(blockedRes.getContentAsString().contains("RATE_LIMIT_EXCEEDED"));
    }

    @Test
    void untrustedRemoteIpCannotBypassLimitViaSpoofedForwardedHeader() throws Exception {
        RateLimitingFilter filter = new RateLimitingFilter(new TrustedIpResolver());

        for (int i = 0; i < 10; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("POST", "/api/auth/login");
            req.setRemoteAddr("203.0.113.25");
            req.addHeader("X-Forwarded-For", "10.0.0." + i);
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, new MockFilterChain());
            assertEquals(200, res.getStatus());
        }

        MockHttpServletRequest eleventh = new MockHttpServletRequest("POST", "/api/auth/login");
        eleventh.setRemoteAddr("203.0.113.25");
        eleventh.addHeader("X-Forwarded-For", "10.0.0.99");
        MockHttpServletResponse blocked = new MockHttpServletResponse();
        filter.doFilter(eleventh, blocked, new MockFilterChain());

        assertEquals(429, blocked.getStatus());
    }
}
