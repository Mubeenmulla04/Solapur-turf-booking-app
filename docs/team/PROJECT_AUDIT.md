# Project Audit — Solapur Turf Booking App (Local Completion Scope)

**Branch Audited:** `security/production-hardening` (`HEAD cf65880`)  
**Audit Scope:** Local development and testing only (Java 21 LTS, Spring Boot 3.4.0, PostgreSQL 17, Flutter 3.38.7, Riverpod 2.6.1, Dio 5.9.1, Razorpay Test Mode, Mailpit, local Firebase client config). Deployment, hosting, Cloudflare, and domain tooling are explicitly out of scope for this local team plan.

---

## 1. Classification of Codebase State (Strictly Verified)

### A. Fully Verified Local Features
- **Authentication Core & Persistence:** `POST /api/auth/login`, `POST /api/auth/refresh` (rotation + reuse detection), DB-persisted logout revocation (`revoked_access_tokens` survives backend restart: verified HTTP `401` before and after JVM restart), `GET /api/auth/me`, RBAC denies (`403`).
- **Concurrency-Safe Booking Reservation Core (`FULL_ONLINE`):** `POST /api/bookings/quote`, `POST /api/bookings` (`FULL_ONLINE` enforced; legacy cash/partial/wallet rejected HTTP `400` on new bookings), `Idempotency-Key` dedup, PostgreSQL GiST exclusion `excl_bookings_no_overlap` (100 concurrent threads -> `1` booked, `99` conflict), 10-min `PENDING` expiration via `BookingExpirationScheduler`, cancellation refund initiation, and `27` historical bookings preserved in `turf_booking_db`.
- **Razorpay Test Verification & Reconciliation:** Server-side order calculation, HMAC verification (`POST /api/payments/verify`), `POST /api/payments/failure`, `POST /api/payments/bookings/{bookingId}/reconcile`, `GET /api/payments/exceptions` + resolve, webhook `eventKey` dedup.
- **Mailpit Local OTP SMTP:** `POST /api/auth/forgot-password/request` delivers real HTML emails to Mailpit (`127.0.0.1:1025`/`8025`).
- **Owner Slot Blocking & Analytics:** `GET /api/owner/slots/all`, `POST /api/owner/slots/toggle-block` (customer booking onto blocked slot returns `409`), `GET /api/bookings/owner-stats`, `GET /api/turfs/owner/my-turfs`, `OwnerSlotsScreen` (`flutter test`).

### B. Partially Completed Features
- **Public Registration & Password Policy:** Works for `USER`, but `RegisterRequest.java:24-25` accepts `"role": "ADMIN"` (`POST /api/auth/register` returned HTTP `201` + `accessToken`), while weak passwords (`@NotBlank` on `Register`, min 6 on `Reset`) differ from 8-char regex on `ChangePasswordRequest`.
- **OTP Reset Flow:** SecureRandom OTP works, but `otp_codes.code` is unhashed, `/forgot-password/request` returns `404` on unknown email (user enumeration), `authService` query has no pessimistic lock, and shared 3/hr `reset` rate-limit bucket in `RateLimitingFilter` triggers HTTP `429` immediately after 2 calls across `/request` + `/reset`.
- **Turf Management & Search Filtering:** Owner create/edit/delete works, but new turfs default to `isVerified=false` (`TurfService.java:225`) with **no Admin verification endpoint**; `TurfService.getFilteredTurfs` filters subscription in Java post-pagination; `findNearestTurfs` `acos(...)` lacks clamping; `TurfListingModel` mixes `size`/`peak_hour_rate`/`image_url` vs `pitchSize`/`isIndoor`.
- **Refunds & Settlements:** Cancellation refund initiation + customer `GET /api/refunds/my-refunds` work, **but live `GET /api/refunds/admin/all?page=1&limit=20` returns HTTP `500`** due to nullable filter parameter typing in `RefundRepository.findWithFilters`; `BookingService.completeBooking` still invokes legacy `generateSettlementForOwner(1st..today)`; `OwnerSettlementScreen` checks `'COMPLETED'` vs `SettlementReportScreen` `'PROCESSED'`.
- **Razorpay Order Creation Scope:** `PaymentOrderRequest` regex (`SUBSCRIPTION|TOURNAMENT_REGISTRATION`) disagrees with `TransactionType` (`OWNER_SUBSCRIPTION|TOURNAMENT_FEE`), returning HTTP `400` in live probe; `application-dev.properties:28` (`rzp_test_dev_placeholder`) misses `PaymentService.java:227` sandbox fallback (`rzp_test_replace_with_your_test_key`).

### C. Broken or Missing Functionality
- **Admin Turf Verification:** Zero API or Flutter control to set `isVerified=true` on owner-created turfs.
- **Booking Reschedule (UI):** Backend `PATCH /api/bookings/{id}/reschedule` exists; zero UI in Flutter (`booking_history_screen.dart`). Also `POST /api/bookings/{id}/request-cancellation` leaves bookings stuck in dead-end `CANCELLATION_REQUESTED`.
- **Wallet Closed Loop:** `POST /api/wallets/topup` returns `400`/`403` stub; `UserWalletScreen` hardcodes `₹500` and mis-parses `result['id']`; `WalletService.debitFunds` is never called anywhere (wallet balances cannot be spent or withdrawn).
- **Teams & Tournaments:** Inverted `ApiResponse` unwraps in `TeamRemoteDatasource` (`:24-26,49-51,61-63`), missing leading `/` in `CreateTournamentScreen` (`'tournaments'`), wrong `/tournaments/register` URL in `TournamentDetailScreen`, hardcoded `creatorId` `11111111-...` & dropped bye teams & draw-to-TeamB bug in `TournamentService`, plus `LazyInitializationException` risk on non-empty rows (`TeamService.getMyTeams`, `TournamentController.getMatches`, `ReviewService.getTurfReviews`, `PricingRuleController`, `OwnerSlotController`).
- **In-App Notifications & User Sessions:** `notifications` table exists without JPA entity/controller; Home/Browse notification bells and `UserSessionsScreen` are static mocks; `Login`/`Register` omit `updateFcmToken()`.

### D. Hardcoded / Dummy Items & Unnecessary Files
- **Hardcoded/Dummy UI:** `UserSessionsScreen` ("iPhone 14 Pro", "MacBook Pro 14\"", no-op tap), `UserHomeScreen` notification sheet, `TurfBrowseScreen` snackbar, `TeamDetailScreen` no-op buttons + fake copy SnackBar, `OwnerProfileScreen` 6 empty `onTap: () {}` tiles, `AdminBookingsScreen` search icon no-op, `AdminTournamentsScreen` settings no-op, `TournamentDetailScreen` `"Registered teams list coming soon"`, `OwnerBookingsScreen` `"Advanced filtering coming soon!"`.
- **Unnecessary/Drifted Files:** Legacy Node/PM2 scripts (`scripts/start-webhook-test.ps1`, `scripts/setup-monitoring.sh`, `scripts/validate-env.sh`, `backend-springboot/run_backend.ps1`), drifted SQL (`database/schema.sql`, `database/performance_indexes.sql`, `database/staging_candidate_indexes.sql`), stale docs (`SECURITY_AUDIT_EXECUTIVE_SUMMARY.md`, `SECURITY_AUDIT_REPORT.md`, `backend-springboot/SECURITY.md`, `backend-springboot/.env.example`, `solapur_turf_app/README.md`, `tests/load/turf-browse.js`).

### E. Outdated Dependencies (Verified via CLI)
- **Backend (`mvnw versions:display-dependency-updates`):** `spring-boot-starter-parent` `3.4.0` (4.2.0 major line exists; stay on 3.4.x/3.5.x for stability), `postgresql` `42.7.4 -> 42.7.15`, `jjwt-*` `0.12.6 -> 0.13.0`, `razorpay-java` `1.4.6 -> 1.4.10`, `firebase-admin` `9.2.0 -> 9.12.0`, `flyway` `10.20.1 -> 13.14.0`, `tika-core` `2.9.1 -> 4.3.0`; `com.h2database:h2` mistakenly in `runtime` scope instead of `test` (`pom.xml:79-82`).
- **Flutter (`flutter pub outdated`):** `dio` `5.9.1 -> 5.11.1`, `razorpay_flutter` `1.4.1 -> 1.4.7`, `flutter_riverpod` `2.6.1 -> 3.5.0`, `go_router` `14.8.1 -> 18.2.1`, `firebase_core` `3.15.2 -> 5.3.0`, `firebase_messaging` `15.2.10 -> 17.2.0`, `flutter_secure_storage` `9.2.4 -> 11.2.0`, `cached_network_image` `3.4.1 -> 4.1.1`; unused deps (`hooks_riverpod`, `flutter_hooks`, `connectivity_plus`, `lottie`, `shimmer`).

### F. Database & Android Config Issues
- `turf_booking_db` (`27` historical bookings) has `0` integrity anomalies and migrates cleanly `V1 -> V2 -> V3` when tested on an isolated copy (`turf_audit_hist_db`), **but itself has not yet had `flyway_schema_history` applied**.
- `V1`–`V3` miss composite indexes for `turf_listings(city, is_active, is_verified)`, `dynamic_pricing_rules(turf_id, is_active)`, `reviews(turf_id, created_at)`, `wallet_transactions(wallet_id, created_at)`, `refunds(user_id, requested_at)`.
- `solapur_turf_app/android/app/src/main/AndroidManifest.xml` **omits `android.permission.INTERNET`** (fatal for release builds) and `POST_NOTIFICATIONS`; `build.gradle.kts` signs release with debug keys (`targetSdk=34`); `solapur_turf_app/android/app/google-services.json` is tracked in Git.
