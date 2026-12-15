# Test Execution Report — Solapur Turf Booking App

All tests reported below were executed locally after the final code modifications on branch `security/production-hardening`. No failing tests were bypassed or suppressed.

---

## 1. Backend Automated Suite (`.\mvnw.cmd -B clean verify`)

- **Command:** `Set-Location 'D:\Nexflow website\backend-springboot'; .\mvnw.cmd -B clean verify -DskipTests=false`
- **Runtime:** Java 21.0.7 · Spring Boot 3.4.0 · PostgreSQL 17.6 (`turf_test_db`, `pgtest` profile) + H2 (`test` context check)
- **Result:** **`Tests run: 13, Failures: 0, Errors: 0, Skipped: 0`** — **`BUILD SUCCESS`** (Total time: `02:23 min`)

| Test Class | Cases | Status | Verified Coverage |
|---|---:|---|---|
| `AuthAndSecurityPgTest` | 2 | **PASSED** (`58.91 s`) | `customerRegisterLoginRefreshRotationLogoutAndRoleGuards` (register/login, role RBAC guards, `/api/test/**` disabled -> 404/403, KYC doc auth guard, refresh token rejected as access token, refresh rotation & reuse revocation, DB logout persistence across cache clears, expired/tampered JWT 401); `invalidLoginAndOtpAttemptLimitEnforcement` (wrong credentials, OTP 5-attempt lockout + rate limiting). |
| `BookingConcurrencyAndPaymentPgTest` | 4 | **PASSED** (`26.83 s`) | `hundredConcurrentRequestsForSameSlotAllowOnlyOneBooking` (**100 concurrent threads contending for the same slot -> exact 1 booked, 99 rejected with conflict**); `overlappingSlotsBlockedSlotsAndOnlineOnlyEnforcement` (overlapping time window rejection, owner `BLOCKED`/`MAINTENANCE` slot enforcement, rejection of non-online checkout on new bookings); `expiredReservationReleaseAllowsRebookingAndLatePaymentLogsException` (10-min reservation timeout release -> slot rebookable, delayed captured payment logged in `payment_exceptions` instead of lost); `paymentFailureRetryVerifyAndDuplicateWebhookIdempotency` (failed payment retry flow, HMAC signature enforcement, duplicate webhook `eventKey` idempotency). |
| `RefundWalletSettlementPgTest` | 2 | **PASSED** (`2.566 s`) | `cancellationOriginalPaymentRefundAndDuplicatePrevention` (cancellation policy window, Razorpay test refund record, duplicate/over-refund rejection); `idempotentPartialRefundsWalletIntegrityAndSettlementDeductions` (partial refund tracking, wallet ledger parity, settlement deducting refunds + commission + gateway fee, blocking double-settlement). |
| `SolapurTurfBackendApplicationTests` | 1 | **PASSED** (`8.971 s`) | `contextLoads` cleanly without requiring host OS env secrets. |
| `WalletServiceTest` | 4 | **PASSED** (`0.546 s`) | `rejectsNegativeDebit`, `rejectsInsufficientBalance`, `rejectsNegativeCredit`, `duplicateCreditDoesNotChangeBalance`. |

---

## 2. Flutter Static Analysis, Tests & Android APK Build

- **Flutter Analyzer:** `flutter analyze --no-pub --fatal-infos` -> **`No issues found!`** (`8.7s`, down from 253 pre-fix issues).
- **Flutter Tests:** `flutter test --no-pub` -> **`17/17 All tests passed!`**:
  - `test/widget_test.dart` (9 unit tests: slot time conversion, adjacency/gap detection, duration, status labels).
  - `test/hardening_test.dart` (7 tests: Cloudflare URL normalization to `/api`, `EXPIRED` & legacy payment method enum parsing, `CacheInterceptor` bypassing `/slots` and `/bookings`, `UnauthorizedInterceptor` terminal 401 token clearing + callback, `ErrorInterceptor` mapping `connectionError`/`connectionTimeout` to `NetworkException`, `UserRefundsScreen` widget test, `OwnerSlotsScreen` widget test).
  - `test/multi_role_workflow_test.dart` (1 multi-screen workflow test covering Login, Customer Refunds, Owner Slot Blocking, and Admin Refunds/Payment Exceptions tab — also wrapped by `integration_test/app_flow_test.dart` for on-device `integration_test` runs).
- **Android Demo APK:** Built cleanly via `.\scripts\build-demo-apk.ps1` -> `solapur_turf_app/build/app/outputs/flutter-apk/app-debug.apk` (`177.7 MB`, SHA-256 `2DAF9CF7672E08E48036274BC5F17D387F620E40748F0183129ACD9ADE57E3DD`, without `.env` bundled into assets).

---

## 3. Live Local + Cloudflare Quick Tunnel + Mailpit E2E Verification

Executed end-to-end against running `dev` Spring Boot backend (`turf_dev_db`) behind `cloudflared` HTTPS (`https://row-memory-assumed-tasks.trycloudflare.com`):

| Scenario Verified Over HTTPS | Outcome |
|---|---|
| `GET /api/health` | **HTTP 200** (`{"status":"UP","service":"Solapur Turf Booking API"}`) |
| HTTP Security Headers | Verified `Strict-Transport-Security`, `Content-Security-Policy`, `Referrer-Policy`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY` |
| `GET /api/turfs` | **HTTP 200** (seeded `Solapur Premier Demo Turf` `72c33ad1-7686-4c1e-81ea-fbfe6a42a68b`) |
| `POST /api/auth/login` (Customer / Owner / Admin) | **HTTP 200 / 200 / 200** |
| RBAC Cross-Role Enforcement | Customer -> `/api/admin/stats` **HTTP 403**; Admin -> `/api/admin/stats` **HTTP 200**; Owner -> `/api/settlement/owner` **HTTP 200** |
| Public Test Endpoint Disabled Behind Tunnel | `POST /api/test/seed-turfs` **HTTP 404** |
| Slot Listing (`GET /api/slots/available`) | **HTTP 200** (`16` slots returned) |
| Booking Creation & Double-Booking Rejection Across Restarts | Initial HTTPS `FULL_ONLINE` booking **HTTP 201** (`order_dev_f757add8e3824f`, ₹1000.00); subsequent duplicate slot attempt **HTTP 409 Conflict** |
| Password Reset OTP Email Delivery (`Mailpit`) | `POST /api/auth/forgot-password/request` **HTTP 200** -> Mailpit API verified `total=1`, Subject `"Solapur Turf - Reset Password OTP"` |

---

## 4. Database Backup & Restore Verification

- **Command:** `.\scripts\backup-restore-test.ps1 -SourceDb turf_booking_db`
- **Outcome:** **PASSED** (`pg_dump -F c` -> `pg_restore` into isolated `turf_backup_verify_db`, SHA-256 `CA66C3228408B15614319241C07DAFB9DFA5E56993C093765DA375EE46530BFC`).
- **Row Parity:** `users=5`, `turf_owners=2`, `turf_listings=2`, `bookings=27` (identical before and after; temporary `turf_backup_verify_db` dropped cleanly; historical `turf_booking_db` untouched).

---

## 5. Scenario Coverage Matrix & Environment Gaps / Blocked Checks

| Mandatory Requirement | Coverage Status | Execution Mode / Honest Limitation |
|---|---|---|
| Registration, login, invalid/expired tokens, RBAC | **Passed** | JUnit + MockMvc PostgreSQL (`AuthAndSecurityPgTest`) + Live HTTPS E2E |
| Concurrent bookings (100 threads), overlaps, expired release | **Passed** | Real PostgreSQL 17 `excl_bookings_no_overlap` (`BookingConcurrencyAndPaymentPgTest`) |
| Payments: success, fail/retry, dup webhooks, delayed payment | **Passed** | Real PostgreSQL + HMAC verification + mocked Razorpay SDK response in `BookingConcurrencyAndPaymentPgTest` |
| Cancellation, refunds, duplicate refund prevention, wallet & settlements | **Passed** | Real PostgreSQL (`RefundWalletSettlementPgTest`) + unit tests (`WalletServiceTest`) |
| Network disconnect, offline/timeout states, Flutter widget flows | **Passed (Unit/Widget)** | `hardening_test.dart` (`ErrorInterceptor` -> `NetworkException` on `connectionError`/`connectionTimeout`, cache bypass, 401) + `multi_role_workflow_test.dart` |
| Flutter `integration_test` / Physical Android Device E2E | **Device Run Pending** | `integration_test/app_flow_test.dart` compiles cleanly (`flutter analyze --fatal-infos`) and shares the verified multi-role suite (`flutter test`); physical device execution requires a connected Android device/emulator ([DEMO_TESTING.md](DEMO_TESTING.md)). |
| OWASP ZAP Dynamic Scan & Local Trivy CLI | **CI Passed / ZAP Pending** | `zap.bat` and `trivy` CLI are not installed locally (`NOT_FOUND`); **GitHub Actions CI Run `49522596952`** passed all 3 jobs (`Backend Build, Flyway & PostgreSQL Tests`, `Flutter Analyze, Test & Debug APK`, and `Dependency & Secret Vulnerability Scan` via Trivy `v0.36.0`). OWASP ZAP dynamic baseline scan remains to run against staging. |
| Live Razorpay Checkout WebView & External Cellular Test | **Pending Manual Device Test** | Verified backend order creation/verification & Cloudflare tunnel HTTPS from workstation; requires physical Android phone on mobile data + `rzp_test_*` SDK sheet. |
