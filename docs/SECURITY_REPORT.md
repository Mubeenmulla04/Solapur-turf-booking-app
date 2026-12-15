# Security Hardening Report — Solapur Turf Booking App

---

## 1. Authentication, Tokens & OTP Hardening

- **JWT Signing & Token-Type Separation (`JwtService`, `JwtAuthenticationFilter`):**
  - Enforces minimum 32-character `JWT_SECRET` in `EnvironmentValidator`.
  - Short-lived access tokens (`jwt.expiration=900000` / 15 minutes default) with explicit `tokenType` validation — `JwtAuthenticationFilter` rejects refresh tokens presented as Bearer access tokens.
  - Refresh tokens (`jwt.refresh-expiration=604800000` / 7 days default) stored hashed in PostgreSQL `refresh_tokens` (`token_id`, `token_hash`, `replaced_by_token_id`, `revoked`).
- **Rotation, Reuse Detection & Durable Logout:**
  - Using a refresh token rotates it atomically; presenting a previously rotated/revoked refresh token revokes active user tokens (`AuthService`).
  - Access token logout writes `jti` to PostgreSQL `revoked_access_tokens` (`TokenBlacklistService`), surviving backend restarts (verified in `AuthAndSecurityPgTest`).
- **Password & OTP Security (`AuthService`, `OtpCode`):**
  - Passwords hashed with `BCryptPasswordEncoder`.
  - OTPs generated using `java.security.SecureRandom` and tracked with `otp_codes.attempts` enforcing a **5-attempt lockout** + rate limiting on reset endpoints.

---

## 2. Authorization, Ownership & Input Controls

- **Role-Based Access Control (`SecurityConfig`, `@EnableMethodSecurity`):**
  - Explicit route segregation: `/api/admin/**` (`ROLE_ADMIN`), `/api/settlement/**` (`ROLE_OWNER` on `/owner`, `ROLE_ADMIN` on admin operations), `/api/owners/**` & `/api/owner/slots/**` (`ROLE_OWNER`), `/api/files/documents/**` (`ROLE_OWNER`/`ROLE_ADMIN`), while `/api/turfs/**`, `/api/slots/**`, `/api/tournaments/**` GETs remain public.
  - JSON `AuthenticationEntryPoint` (`401`) and `AccessDeniedHandler` (`403`) ensure consistent unauthenticated/unauthorized API responses without stack trace leakage.
  - `TurfService` ignores client-supplied `isFeatured` in owner turf creation/updates (`C-12`).
- **Disabled Dev/Test Endpoints Behind Tunnel (`EnvironmentValidator`, `TestSeederController`, `GlobalExceptionHandler`):**
  - When `CLOUDFLARE_TUNNEL_ACTIVE=true` and `TEST_ENDPOINTS_ENABLED=true`, `EnvironmentValidator` aborts application startup.
  - Under normal `dev` tunnel execution (`TEST_ENDPOINTS_ENABLED=false`), `POST /api/test/seed-turfs` returns **HTTP 404** (verified over live Cloudflare Quick Tunnel HTTPS).
- **Database Safety:** Parameterized JPA/JPQL queries across repositories; `DDL_AUTO=validate` paired with Flyway migrations; `FileUploadValidator` Apache Tika MIME validation on uploads.

---

## 3. Transport, Headers, Proxy IP & Webhook Verification

- **HTTP Security Headers (`SecurityHeadersFilter` — verified live over Cloudflare HTTPS):**
  - `X-Content-Type-Options: nosniff`
  - `X-Frame-Options: DENY`
  - `Strict-Transport-Security: max-age=31536000; includeSubDomains; preload`
  - `Referrer-Policy: strict-origin-when-cross-origin`
  - `Content-Security-Policy` (`frame-ancestors 'none'`, `base-uri 'self'`, `form-action 'self'`)
  - `Permissions-Policy` & `Cache-Control: no-store, no-cache, must-revalidate, private` on `/api/**`.
- **Trusted Proxy Resolution (`TrustedIpResolver`) & Rate Limiting (`RateLimitingFilter`):**
  - Reads `CF-Connecting-IP` / `X-Forwarded-For` **only** when `request.getRemoteAddr()` is loopback (`127.0.0.1`, `0:0:0:0:0:0:0:1`, `::1`), blocking client IP spoofing against lockout and Bucket4j throttling.
- **CORS (`SecurityConfig`):** Eliminated `* + allowCredentials=true` validation errors and duplicate filter beans; explicit dev origins by default (`http://localhost:3000,http://localhost:8080`).
- **Razorpay Webhook Verification (`RazorpayWebhookFilter`, `PaymentService`):** Removed brittle 7-IP allowlist that failed behind Cloudflare Quick Tunnels; enforces mandatory `X-Razorpay-Signature` HMAC-SHA256 verification and `eventKey` idempotency.

---

## 4. Network Exposure, Secrets & Vulnerability Scanning Status

- **Zero Exposed Internal Services:** `deploy/compose.dev.yaml`, `scripts/dev-start.ps1`, and `mailpit` bind PostgreSQL (`5432`) and Mailpit (`1025`/`8025`) strictly to loopback (`127.0.0.1`/`localhost`). Only HTTP port `8080` is exposed via ephemeral Cloudflare Quick Tunnel during remote demos.
- **Zero Secrets in New Commits / APK:**
  - `.gitignore` excludes `deploy/.env`, `.local-dev/`, `*.dump`, `*.apk`, `serviceAccountKey*.json`, new/untracked `google-services.json`, and Keystore files. (`pubspec.yaml` also no longer bundles `.env` as a Flutter asset.)
  - Note: Pre-existing tracked `solapur_turf_app/android/app/google-services.json` contains a Firebase client app config/API key from prior repository history; configure Android package + SHA-1 restriction in Google Cloud Console before release.
  - `build-demo-apk.ps1` / `.sh` and `dev-start.ps1` / `.sh` reject `rzp_live_*` credentials in local dev/demo.
- **Vulnerability & DAST Scanning Status:**
  - `.github/workflows/quality-checks.yml` runs Aquasecurity **Trivy** `v0.36.0` (`secret`, `misconfig` with `exit-code: 1` on `CRITICAL,HIGH`, skipping only pre-existing `google-services.json`, plus `vuln` audit) — verified passing in GitHub Actions Run `49522596952`.
  - **Local CLI availability check:** Neither `trivy` nor `zap.bat` (OWASP ZAP) is installed on this Windows machine (`NOT_FOUND` verified), so automated Trivy scans run in GitHub Actions CI and dynamic OWASP ZAP baseline scan remains to be run against staging before production cutover.

---

## 5. Mandatory Pre-Production Secret Rotation

Prior commits on `origin/main` before the `security/production-hardening` branch contained hardcoded development/service values. **Before public release:**
1. Rotate any previously committed `JWT_SECRET`, `RAZORPAY_KEY_ID` / `RAZORPAY_KEY_SECRET`, Gmail SMTP App Password (`SPRING_MAIL_PASSWORD`), PostgreSQL passwords, Google Drive folder/service-account keys, and Firebase admin credentials.
2. Optionally scrub Git history (`git filter-repo`) if keeping the repository public.
