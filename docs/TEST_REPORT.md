# Test Execution Report — Solapur Turf Booking App

All tests reported below were executed locally after the final code modifications on branch `security/production-hardening`. No failing tests were bypassed or suppressed.

---

## 1. Backend Automated Suite (`.\mvnw.cmd -B clean verify`)

- **Command:** `Push-Location 'backend-springboot'; .\mvnw.cmd -B clean verify; Pop-Location`
- **Runtime:** Java 21.0.7 · Spring Boot 3.4.0 · PostgreSQL 17.6 (`turf_test_db`, `pgtest` profile) + H2 (`test` context check)
- **Result:** **`Tests run: 24, Failures: 0, Errors: 0, Skipped: 0`** — **`BUILD SUCCESS`** (Total time: `02:54 min`)

| Test Class | Cases | Status | Verified Coverage |
|---|---:|---|---|
| `AdminNotificationSecurityPgTest` | 2 | **PASSED** (`55.53 s`) | `PlatformSettings` bean validation (`400`), `MaintenanceModeInterceptor` (`503 MAINTENANCE_MODE`), `AuditLogDto.actor`, persistent `/api/notifications/*` broadcasts (`403` cross-user, `200` `PATCH /read`), 11-image upload cap (`400`), `HtmlUtils.htmlEscape`, `ValidationUtil.maskEmail`, and fail-safe `EnvironmentValidator`. |
| `AuthAndSecurityPgTest` | 3 | **PASSED** (`2.324 s`) | Role RBAC guards (`ADMIN` register `403`, weak password `400`), typeless/expired/tampered JWT `401`, persisted `refresh_tokens` validation & rotation/logout revocation, SHA-256 OTP hash + 5-attempt lockout, and `PUT /api/users/me` `@JsonAlias("fullName")` + invalid phone `400`. |
| `BookingConcurrencyAndPaymentPgTest` | 5 | **PASSED** (`24.75 s`) | 100 concurrent slot threads (`1` booked, `99` rejected), overlapping & `BLOCKED` slot enforcement, `FULL_ONLINE` enforcement, 10-min reservation expiry release & delayed `payment_exceptions` capture logging, failed payment retry + HMAC webhook idempotency, and `PATCH /api/bookings/{id}/reschedule` same-rate success / occupied or higher-rate rejection. |
| `RefundWalletSettlementPgTest` | 3 | **PASSED** (`8.325 s`) | Admin refund nullable filter queries (`200`), `WALLET_TOPUP` & `/wallets/withdraw`, `OWNER_SUBSCRIPTION`, `Coupon` discount, owner 100% cancel & `CANCELLATION_REQUESTED`, partial refund capture caps, `refund.processed` webhook, and settlement net math (`gross - refunds - commission - gatewayFee`). |
| `TeamTournamentReviewPgTest` | 3 | **PASSED** (`7.623 s`) | Captain membership & `SecureRandom` invite redaction, `PESSIMISTIC_WRITE` tournament capacity lock + verified `TOURNAMENT_FEE` tx + bye bracket + draw `400`, public `GET /api/reviews/**`, and `CONFIRMED`/`COMPLETED` review eligibility. |
| `TurfAndSlotHardeningPgTest` | 1 | **PASSED** (`1.922 s`) | `openingTime >= closingTime` `400`, unverified turf hiding (`404`), `PUT /api/admin/turfs/{id}/verify`, clamped `NEAREST` Haversine, `PricingRuleDto` IDOR protection, and `toggleSlotBlock` `409` on active booking overlap. |
| `RateLimitingFilterTest` | 2 | **PASSED** (`0.614 s`) | Default `10/min` auth bucket permits 10 calls and rejects 11th with HTTP `429` (`RATE_LIMIT_EXCEEDED`); untrusted client IP cannot spoof `X-Forwarded-For`. |
| `SolapurTurfBackendApplicationTests` | 1 | **PASSED** (`10.31 s`) | `contextLoads` cleanly with `EnvironmentValidator` passing `0` warnings. |
| `WalletServiceTest` | 4 | **PASSED** (`0.642 s`) | Negative debit/credit rejection, insufficient balance rejection, and idempotent credit ledger behavior. |

---

## 2. Flutter Static Analysis, Tests & Android APK Build

- **Flutter Clean & Analyzer:** `flutter clean && flutter pub get && flutter analyze --no-pub --fatal-infos` -> **`No issues found!`** (`32.1s`).
- **Flutter Tests:** `flutter test --no-pub` -> **`24/24 All tests passed!`** (`22s`, `0` skipped):
  - `test/widget_test.dart` (`9` unit tests): slot time conversion, adjacency/gap detection, duration, status labels.
  - `test/hardening_test.dart` (`3` tests): Cloudflare URL normalization to `/api`, `EXPIRED` & legacy payment method enum parsing, `CacheInterceptor` bypassing `/slots` and `/bookings`.
  - `test/multi_role_workflow_test.dart` (`5` tests): Login, Customer Refunds, Owner Slot Blocking, and Admin Refunds/Payment Exceptions flow (also wrapped by `integration_test/app_flow_test.dart`).
  - `test/phase24_workflows_test.dart` (`7` tests): `BookingScreen` hold reset & idempotency increment, `BookingHistoryScreen` reschedule modal & cancel double-tap spinner, `UserWalletScreen`, `OwnerDynamicPricingScreen` dropdown switch, `TeamDetailScreen`, `TournamentDetailScreen` live `TEAMS` tab, and `AdminBookingsScreen` `Try Again` + search filter.
- **Android Demo APK:** Built cleanly via `.\scripts\build-demo-apk.ps1 -AllowLocal` (`441.1s`) -> `solapur_turf_app/build/app/outputs/flutter-apk/app-debug.apk` (**`154.01 MB`**, SHA-256 `46FC169EACBFE44DD0762E20EAFB7E1568D26A6D5730E53C8F213614A5298F11`, reduced by ~23.7 MB after removing unused assets & packages).

---

## 3. Live Local Stack + Mailpit E2E Verification (`dev` Profile)

Executed end-to-end against running `dev` Spring Boot backend (`turf_dev_db` + `Mailpit` `127.0.0.1:8025` + `.\scripts\dev-start.ps1 -NoTunnel`):

| Scenario Verified Live | Outcome |
|---|---|
| Full 3-Role End-to-End Suite (`verify-e2e-dev.ps1`) | **PASSED (`49 / 49` assertions, `0` HTTP `500` errors)** |
| Health, Swagger & Mailpit | `GET /api/health` **200**, `/swagger-ui/index.html` **200**, Mailpit `/api/v1/messages` **200** |
| Customer Authz, Discovery, Online Booking & Cancel | Login **200**, `/api/admin/stats` blocked **403**, public test seeder **404**, turf/slots **200**, `FULL_ONLINE` booking **201**, duplicate overlap **409**, cancel + refund & review eligibility checks passed |
| Teams + Password Reset OTP (`Mailpit`) | Team creation (`inviteCode`), join/leave flows **2xx/4xx**, and forgot-password OTP delivered to Mailpit |
| Owner Workflows | Slot calendar & blocking **200**, dynamic pricing rules **200**, settlement summary **200**, turf create & clean `DELETE /api/turfs/{id}` (`200` after child slot/rule transactional cleanup) |
| Admin Workflows, Broadcast & Logout Revocation | Owner KYC/turf verify **200**, persistent notification broadcast **200**, `POST /api/auth/logout` token revocation enforced across subsequent calls (`401`) |

*(Previously verified over Cloudflare Quick Tunnel HTTPS `https://row-memory-assumed-tasks.trycloudflare.com` during Phase 01–04: `Strict-Transport-Security`, `Content-Security-Policy`, `Referrer-Policy`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, RBAC `403`, `/api/test/seed-turfs` `404`, `409 Conflict`, and Mailpit OTP `total=1`.)*

---

## 4. Database Backup & Restore Verification

- **Command:** `.\scripts\backup-restore-test.ps1 -SourceDb turf_booking_db`
- **Outcome:** **PASSED** (`pg_dump -F c` -> `pg_restore` into isolated `turf_backup_verify_db`, SHA-256 `FB0E67863927B06F527181A26B7442B23C0898A03B8D4121181085EC88CC9221`).
- **Row Parity:** Exact parity verified across all `24` tables (`bookings=27`, `users=5`, `turf_owners=2`, `turf_listings=2`, `reviews=2`, `user_wallets=5`, `teams=1`, `team_members=1`, `platform_settings=1`, `audit_logs=10`; temporary `turf_backup_verify_db` dropped cleanly; historical `turf_booking_db` confirmed untouched with `BOOKINGS_COUNT=27`).

---

## 5. Scenario Coverage Matrix & Environment Gaps / Blocked Checks

| Mandatory Requirement | Coverage Status | Execution Mode / Honest Limitation |
|---|---|---|
| Registration, login, invalid/expired tokens, RBAC, rate limit | **Passed** | JUnit + MockMvc PG17 (`AuthAndSecurityPgTest`, `RateLimitingFilterTest`) + Live E2E |
| Concurrent bookings (100 threads), overlaps, reschedule, expiry release | **Passed** | Real PostgreSQL 17 `excl_bookings_no_overlap` (`BookingConcurrencyAndPaymentPgTest`) |
| Payments: success, fail/retry, dup webhooks, delayed payment | **Passed** | Real PostgreSQL + HMAC verification + mocked Razorpay SDK response in `BookingConcurrencyAndPaymentPgTest` |
| Cancellation, refunds, duplicate refund prevention, wallet & settlements | **Passed** | Real PostgreSQL (`RefundWalletSettlementPgTest`) + unit tests (`WalletServiceTest`) |
| Network disconnect, offline/timeout states, Flutter widget flows | **Passed (Unit/Widget)** | `hardening_test.dart`, `multi_role_workflow_test.dart`, and `phase24_workflows_test.dart` (`24/24` passing) |
| Flutter `integration_test` / Physical Android Device E2E (`M22-T04`) | **BLOCKED (Environment)** | Android `cmdline-tools` absent, `0` AVDs created, and `adb devices` empty (zero USB handsets connected); UI tests run via `flutter test` widget suite meanwhile. |
| OWASP ZAP Dynamic Scan & Local Trivy CLI | **CI Passed / ZAP Pending** | `zap.bat` and `trivy` CLI are not installed locally (`NOT_FOUND`); **GitHub Actions CI Run `49522596952`** passed all 3 jobs including Trivy `v0.36.0`. OWASP ZAP dynamic scan remains to run against staging. |
| Live Razorpay Checkout WebView & External Cellular Test | **Pending Manual Device Test** | Verified backend order creation/verification & Quick Tunnel HTTPS from workstation; requires physical Android phone on mobile data + `rzp_test_*` SDK sheet. |
