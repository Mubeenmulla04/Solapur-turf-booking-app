# Implementation Report — Solapur Turf Booking App

**Branch:** `security/production-hardening`  
**Stack Baseline:** Java 21 LTS · Spring Boot 3.4.0 · PostgreSQL 17 · Flyway (`V1`–`V3`) · Flutter 3.38+ (`sdk >=3.0.0 <4.0.0`) · Riverpod 2.6 · Dio 5.7 · GoRouter 14.6

---

## 1. Backend Modular Monolith Architecture

All 192 backend Java source files under `com.solapur.turf` were reorganized from flat layer packages into cohesive domain modules:
- **Domain modules:** `auth`, `user`, `turf`, `booking`, `payment`, `refund`, `wallet`, `settlement`, `notification`, `admin`, `team`, `tournament`
- **Cross-cutting packages:** `common` (`ApiResponse`, `ErrorResponse`, `GlobalExceptionHandler`, `TimeProvider`, `RequestCorrelationFilter`, `TrustedIpResolver`, `AuthorizationUtil`, `FileUploadValidator`), `config` (`SecurityConfig`, `OpenApiConfig`, `RazorpayConfig`, `EnvironmentValidator`, `WebConfig`, `DevDataInitializer`, `JpaAuditingConfig`)
- **Cross-cutting improvements:**
  - `RequestCorrelationFilter` propagates `X-Request-Id` into SLF4J MDC (`[%X{requestId:-none}]`) and HTTP response headers.
  - `GlobalExceptionHandler` handles domain exceptions, validation errors, `DataIntegrityViolationException` -> HTTP `409 Conflict`, and disabled/unknown routes (`NoResourceFoundException`, `NoHandlerFoundException`) -> HTTP `404`, method mismatch -> `405`, media type mismatch -> `415`.
  - `TimeProvider` enforces explicit `ZoneId.of("Asia/Kolkata")` (`app.timezone=Asia/Kolkata`) across booking validation, expiry scheduling, refund policy windows, and settlements.
  - `OpenApiConfig` (`springdoc-openapi-starter-webmvc-ui:2.7.0`) documents endpoints with Bearer JWT scheme (disabled/restricted outside `dev`).

---

## 2. Dependency Upgrades & Build Stabilization

- **Backend (`backend-springboot/pom.xml`):**
  - Java upgraded to **21 LTS** (`<java.version>21</java.version>`).
  - Added `flyway-core` and `flyway-database-postgresql`.
  - Added `springdoc-openapi-starter-webmvc-ui` (`2.7.0`).
  - Excluded duplicate `com.vaadin.external.google:android-json` from `spring-boot-starter-test` to resolve classpath conflicts with `org.json`.
  - Retained `jjwt` `0.12.6`, `razorpay-java` `1.4.6`, `bucket4j-core` `8.10.1` (migrated to non-deprecated `Bandwidth.builder()...refillIntervally`), `firebase-admin` `9.2.0`, `tika-core` `2.9.1`.
  - Added `src/test/resources/application-pgtest.properties` targeting `turf_test_db` alongside offline test properties so `.\mvnw.cmd -B clean verify` runs cleanly with zero manual environment setup.
- **Flutter / Android (`solapur_turf_app/`):**
  - Tuned `android/gradle.properties` (`-Xmx3G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=512m`) with Java 17 target compatibility in `android/app/build.gradle.kts` (`desugar_jdk_libs:2.0.4`).
  - Resolved all 253 pre-existing `flutter analyze` issues (deprecated `withOpacity` -> `withValues`, `SharePlus.instance.share`, `LocationSettings`, `mounted` guards, controller disposal, dead code removal).

---

## 3. PostgreSQL Schema & Flyway Migrations

Historical production-shaped local database `turf_booking_db` (`users=5`, `turf_owners=2`, `turf_listings=2`, `bookings=27`) was preserved untouched, with separate `turf_dev_db` and `turf_test_db` databases created cleanly:
- **`V1__baseline_schema.sql`:** Exact 1:1 schema alignment matching live JPA entities (`btree_gist` extension + core tables).
- **`V2__hardening_and_constraints.sql`:**
  - Cleans legacy `audit_logs` columns (`ALTER TABLE` removed from `SolapurTurfBackendApplication`).
  - Adds `otp_codes.attempts`.
  - Replaces legacy `unique_slot` with `excl_bookings_no_overlap` GiST exclusion constraint on `(turf_id, booking_date, tsrange((booking_date + start_time), (booking_date + end_time), '[)'))` where `booking_status NOT IN ('CANCELLED', 'EXPIRED')`.
  - Adds `bookings.reserved_until`, `expired_at`, `idempotency_key`, `settlement_id`, and unique partial index `uk_bookings_user_idempotency`.
  - Creates persistent `refresh_tokens`, `revoked_access_tokens`, `settlement_items` (`booking_id UNIQUE`), `payment_exceptions`, `refunds` (`idempotency_key` & capture-cap constraints).
- **`V3__performance_indexes.sql`:** Adds 16 composite and partial indexes across `turf_listings`, `bookings`, `otp_codes`, `settlements`, `settlement_items`, `transactions`, `refunds`, `payment_exceptions`, `refresh_tokens`, `users`, and `audit_logs`.

---

## 4. Booking Engine, 100% Online Payments & Financial Ledger

- **Concurrency-Safe Booking Engine (`BookingService`, `BookingExpirationScheduler`, `BookingController`):**
  - Rejects legacy non-online checkout modes (`CASH_AT_VENUE`, `PARTIAL_ONLINE`, ₹50 advance, `WALLET`) on all new bookings; accepts only `FULL_ONLINE`/`ONLINE` while preserving historical records for reads/refunds/reporting.
  - Enforces pessimistic turf locks + inline expired-`PENDING` release + GiST exclusion constraint, translating DB conflicts to HTTP `409 Conflict`.
  - Enforces `AvailabilitySlotRepository` `BLOCKED`/`MAINTENANCE` overlap checks, past-date/time & operating-hours checks, `maxBookingsPerUser`, and safe `rescheduleBooking`.
  - Configurable `booking.reservation.expiry-minutes=10` automatically released via `@Scheduled` `BookingExpirationScheduler`.
  - Added server-side `POST /api/bookings/quote` price calculation.
- **Full Online Payments (`PaymentService`, `PaymentController`, `RazorpayWebhookFilter`):**
  - Server-calculated amount -> Razorpay order creation (non-`prod` local sandbox fallback strictly limited to placeholder test key `rzp_test_replace_with_your_test_key`; live/real `rzp_test_*` keys invoke SDK + HMAC-SHA256 signature verification).
  - Removed brittle webhook IP allowlist in `RazorpayWebhookFilter`; enforces `X-Razorpay-Signature` HMAC-SHA256 verification cleanly behind Cloudflare Tunnel.
  - Duplicate payment/webhook idempotency (`eventKey`), delayed captured payment recording into `payment_exceptions`, payment reconciliation endpoint (`/api/payments/reconcile/{bookingId}`), and subscription capture verification in `OwnerService`.
- **Refunds, Wallet & Settlements (`RefundService`, `WalletService`, `SettlementService`, `AdminController`):**
  - Cancellation and `POST /api/admin/bookings/{bookingId}/refund` unified into `RefundService`, bounded by captured payment amount (`resolvePaidAmountCap` + cumulative `sumCommittedRefundsByBookingId`), idempotency keys, Razorpay refund integration, `ORIGINAL_PAYMENT` vs legacy `WALLET` ledger credits, and `AuditLogService` logging.
  - `SettlementService` computes `gross - totalRefunds - commissionAmount (10% default) - gatewayFee (2% default)`, links immutable `settlement_items` (`booking_id UNIQUE`) + `booking.settlementId` to stop double-counting, and explicitly separates `SIMULATED_DEV` payouts from `MANUAL_BANK_TRANSFER`.

---

## 5. Flutter App Improvements

- **Configuration & Auth (`app_constants.dart`, `api_client.dart`, `interceptors.dart`, `auth_provider.dart`, `app_router.dart`):**
  - `--dart-define=API_BASE_URL` normalized via `AppConstants.normalizeApiBaseUrl(...)` ensuring `/api` suffix, with non-fatal `.env` fallback and removal of `cashBookingAdvanceAmount = 50.0`.
  - `UnauthorizedInterceptor` implements synchronized single-flight refresh-token rotation (`Completer<bool>`) + `forceSessionExpired()` redirect; `CacheInterceptor` caches `/turfs`, `/turfs/search`, `/tournaments` GETs only.
  - `app_router.dart` guards `/user/*`, `/owner/*`, `/admin/*` by role and wires `/user/refunds`, `/owner/slots`, `/admin/refunds`.
- **Role Screens & Checkout:**
  - **Customer:** `BookingScreen` displays dynamic slot sums, full online checkout only, double-tap `_submitting` guard, 10-min reservation countdown timer + `Verify Status` reconciliation banner, `CachedNetworkImage`, and `UserRefundsScreen` (`/user/refunds`).
  - **Owner:** `OwnerSlotsScreen` (`/owner/slots`), `OwnerBookingsScreen` (hides Cash Collect on `FULL_ONLINE`/`EXPIRED`), `OwnerSettlementScreen` (`/settlement/owner`).
  - **Admin:** `AdminRefundsScreen` (`/admin/refunds` with refunds + payment exceptions), `AdminBookingsScreen` (`/admin/bookings/$id/refund`), `SettlementReportScreen` (`settlementAmount` breakdown + `+ Generate`).

---

## 6. Local Dev Tooling, Tunneling & CI/CD

- **Scripts created:** `scripts/dev-start.ps1` / `.sh`, `dev-stop.ps1` / `.sh`, `tunnel-start.ps1` / `.sh`, `build-demo-apk.ps1` / `.sh`, `backup-restore-test.ps1`.
- **Deploy templates created/updated:** `deploy/compose.dev.yaml` (Postgres 16 + Mailpit 1.22 bound to `127.0.0.1`), `deploy/.env.example`, `deploy/README.md`.
- **Load testing:** `tests/load/solapur-turf-load.js` (`k6`).
- **GitHub Actions (`.github/workflows/quality-checks.yml`):** JDK 21 LTS, PostgreSQL 16 service container, `./mvnw -B clean verify`, `flutter analyze --no-pub --fatal-infos`, `flutter test --no-pub`, debug APK build + artifact upload, and Trivy secret/misconfig + vulnerability scans.
