# Security Audit Register (Local Development Baseline)

## Verified Controls Already Working
- BCrypt passwords, `SecureRandom` OTP generation, JWT `Access`/`Refresh` token separation (`JwtAuthenticationFilter`), DB-persisted refresh rotation & logout revocation (`revoked_access_tokens` survives backend restart), HSTS/CSP/XFO/nosniff headers, `TrustedIpResolver` (loopback proxy headers), Apache Tika MIME upload checks, parameterized SQL/JPQL queries, HMAC-SHA256 Razorpay webhook verification.

## Open Security Findings Requiring Fix
1. **P0 — Admin Self-Registration (`BUG-004`):** `RegisterRequest` allows `"role": "ADMIN"` (`POST /api/auth/register` returns HTTP `201` + signed token live). Restrict public registration to `USER` / `OWNER`.
2. **P0 — Refresh DB Bypass & Typeless JWT (`BUG-005`):** `AuthService.refreshToken` skips DB validation if `stored == null`; `JwtService.isAccessToken` permits `tokenType == null`.
3. **P0 — PricingRule Mass-Assignment IDOR (`BUG-006`):** `PricingRuleController.addRule` binds raw `DynamicPricingRule` with client `id`, enabling cross-owner rule overwrite; `deleteRule` omits `turfId` match.
4. **P1 — Team `inviteCode` IDOR:** `GET /api/teams/{id}` returns `inviteCode` to any authenticated non-member user.
5. **P1 — OTP Brute-Force Lock, Plaintext & User Enumeration (`BUG-015`):** OTP stored plaintext, fetched without pessimistic lock, unknown email returns `404`, and shared `3/hr` bucket blocks legitimate reset attempts after 2 tries.
6. **P1 — RateLimiter Lock & Single-Bucket DoS (`BUG-017`):** Global `synchronized` lock + overflow collapsing all new IPs over 20k into 1 shared `100/min` bucket.
7. **P1 — Default-Profile EnvironmentValidator (`BUG-017`):** Logs errors without aborting if `-Dspring.profiles.active=prod` omitted.
8. **P1 — Password Policy & Revocation Inconsistency:** `ResetPasswordRequest` & `RegisterRequest` allow <8 char/weak passwords; `UserService.changePassword` does not revoke refresh tokens; lockout key in `SecurityAuditService` is case-sensitive.
9. **P1 — Raw Secret/PII Logging & Exception Leaks:** `notification_service.dart:61` prints raw FCM token; `EmailService`/`NotificationService`/`DatabaseBackupService` log plaintext emails/file paths; `OwnerService`/`AdminController` return raw exception messages; tracked `google-services.json` noted for Console restriction.
10. **P2 — Email HTML Injection (`BUG-020`):** `EmailService` embeds `userName`, `turfName`, `reason` without `HtmlUtils.htmlEscape`.
