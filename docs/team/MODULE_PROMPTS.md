# Individual Developer Prompts — Local Completion (Part 1: M01–M13)

> **Global Team Rules (Mandatory for Every Developer):**
> 1. **Scope:** Local development & testing ONLY (`localhost:8080`, local PostgreSQL 17, Mailpit `127.0.0.1:1025`/`8025`, Razorpay Test Mode `rzp_test_*`). **Zero deployment, Cloudflare, domain, hosting, or paid services.**
> 2. **Business Rule:** 100% online payments (`FULL_ONLINE`) on all new bookings; preserve historical data (`turf_booking_db`: 27 bookings).
> 3. **File Boundaries:** Modify ONLY the files listed under your module ownership. Do NOT touch sibling modules; follow frozen DTO contracts in [`TASK_TRACKER.csv`](./TASK_TRACKER.csv).
> 4. **Strict Proof:** No task is `Verified Complete` until tests execute cleanly locally (`mvnw clean verify` / `flutter analyze --no-pub --fatal-infos` / `flutter test --no-pub`).

---

## Prompt M01 — Project Architecture & Dependencies (`BE-Core`)
- **Responsibilities:** Standardize core exception mapping, Maven scopes, and clean Flutter bootstrap configuration.
- **Existing Analysis:** `GlobalExceptionHandler` lacks `IllegalArgumentException` and `PropertyReferenceException` handlers (verified live HTTP `500` on bad UUID `/api/teams/not-a-uuid` and bad sort `/api/users?sort=nonExistentProp`). `pom.xml` scopes `h2` as `runtime` instead of `test`. `src/test/resources/application.properties` omits `spring.jpa.open-in-view=false`. Flutter `main.dart:14` attempts loading `.env` missing from `pubspec.yaml` assets.
- **Owned Files:** `common/GlobalExceptionHandler.java`, `backend-springboot/pom.xml`, `backend-springboot/src/test/resources/application.properties`, `solapur_turf_app/lib/main.dart`, `lib/core/constants/app_constants.dart`.
- **Required Functionality & Improvements:** Map `IllegalArgumentException` and Spring Data `PropertyReferenceException` to HTTP `400` `ErrorResponse`; move `h2` to `<scope>test</scope>` and declare `com.google.auth:google-auth-library-oauth2-http` explicitly; set `spring.jpa.open-in-view=false` in test properties; make `CONNECT_TIMEOUT`/`RECEIVE_TIMEOUT` configurable via `--dart-define` and guard `dotenv` cleanly.
- **DB/API/Security:** No direct DB schema change; prevents internal exception leakage.
- **Dependencies:** Blocks `M02`, `M04`–`M08`, `M14`, `M16`, `M17`, `M19`.
- **Testing & Acceptance Criteria:** Send bad UUID and invalid sort -> `400 JSON`; run `mvnw clean verify` (0 `open-in-view` warnings; H2 absent from `target/*.jar` `BOOT-INF/lib`).
- **Deliverables:** Updated core files + passing MockMvc 400 assertion tests.

---

## Prompt M02 — Registration, Login, OTP & Authentication (`BE-Auth`)
- **Responsibilities:** Harden signup role enforcement, password policy, refresh token DB verification, and OTP reset security.
- **Existing Analysis:** `POST /api/auth/register` with `"role":"ADMIN"` returned **HTTP `201`** and issued `accessToken` live! `AuthService.refreshToken` skips DB check if `stored == null`; `JwtService.isAccessToken` permits typeless JWTs. `OtpCode.code` is plaintext, read without lock, `forgot-password/request` leaks `404` on unknown email, and `/request` + `/reset` share a `3/hr` IP bucket returning `429` on reset attempt #2.
- **Owned Files:** `auth/RegisterRequest.java`, `auth/ResetPasswordRequest.java`, `auth/AuthController.java`, `auth/AuthService.java`, `auth/JwtService.java`, `auth/OtpCode.java`, `auth/OtpCodeRepository.java`, `auth/RefreshTokenRepository.java`, `auth/SecurityAuditService.java`, `user/UserService.java` (changePassword unification only).
- **Required Functionality & Bugs Fixed:** Reject `"ADMIN"` in public `/auth/register` (`400`/`403`); share strong 8-char password regex across Register/Reset/ChangePassword; revoke refresh tokens in `UserService.changePassword`; fail `401` on `refreshToken` if `refresh_tokens` row missing; require `tokenType=access`; hash OTPs + lock with `@Lock(PESSIMISTIC_WRITE)`; return generic `200` on unknown forgot-password email; coordinate separate `/request` vs `/reset` buckets with `BE-Core`; schedule `deleteExpiredBefore` cleanup; lowercase lockout key.
- **Dependencies:** Requires `M01`; coordinates with `M19` on `RateLimitingFilter` buckets and `M26` on pending owners.
- **Testing & Acceptance Criteria:** Live & PG MockMvc tests proving `ADMIN` signup `403`, missing DB refresh `401`, typeless JWT `401`, unknown email OTP `200`, 5 wrong OTPs give `400` without early `429`.
- **Deliverables:** Hardened `auth/` services + expanded `AuthAndSecurityPgTest`.

---

## Prompt M03 — User Profile & Customer Management (`BE-Auth`, `FL-Cust`)
- **Responsibilities:** Align profile update contracts and persist full user metadata across Flutter cold restarts.
- **Existing Analysis:** `UpdateUserProfileRequest` declares `email`, `bio`, `address`, `city` unused/dropped; `UserService.deleteUser` fails on FK constraints if user captains a `Team` or authored a `Review`; Flutter `TokenStorage.saveUserMeta` omits `email`/`phone` (`AuthNotifier.build()` restores `email: ''`); `UserPreferencesScreen` reads `valueOrNull` once in `initState`.
- **Owned Files:** `user/UpdateUserProfileRequest.java`, `user/UserController.java`, `user/UserService.java`, `solapur_turf_app/lib/core/network/token_storage.dart`, `features/auth/presentation/providers/auth_provider.dart`, `features/profile/presentation/screens/user_preferences_screen.dart`, `user_edit_profile_screen.dart`.
- **Required Improvements:** Clean up unbacked `bio/address/city` or store cleanly; guard FK cleanup before `deleteUser`; save/restore `email` & `phone` in `TokenStorage`; fix `UserEditProfileScreen` not to mutate controllers inside `build()`.
- **Dependencies:** `M02`.
- **Testing & Acceptance Criteria:** App restart preserves profile email; deleting a user with reviews/team succeeds cleanly; `flutter test` verifies preferences preload.
- **Deliverables:** Synced profile API + Flutter storage/screen tests.

---

## Prompt M04 — Turf Listing, Search & Filtering (`BE-CoreBiz`, `FL-Cust`)
- **Responsibilities:** Complete admin turf verification lifecycle, SQL filtering accuracy, and Flutter model alignment.
- **Existing Analysis:** `TurfService.createTurf` sets `isVerified=false` and `TurfListingRepository.findFiltered` requires `isVerified=true`, yet no Admin verify endpoint exists. `getFilteredTurfs` post-filters owner subscription in Java after SQL `PageRequest`; `findNearestTurfs` `acos(...)` lacks `[-1.0, 1.0]` clamping; `GET /turfs/{id}` & `GET /slots/available` don't check `isVerified`; Flutter `TurfListingModel` mixes `size`/`peak_hour_rate`/`image_url` vs `pitchSize`/`isIndoor`.
- **Owned Files:** `turf/TurfService.java`, `turf/TurfListingRepository.java`, `turf/SlotService.java`, `admin/AdminController.java` (single `verifyTurf` endpoint coordinated with `BE-FinSoc`), `solapur_turf_app/lib/features/turf/**`.
- **Required Improvements:** Add `PUT /api/admin/turfs/{turfId}/verify` (`ADMIN` only); move subscription/active/verified filter into JPQL/SQL; clamp `LEAST(1.0, GREATEST(-1.0, ...))` inside `acos`; guard public turf/slot detail reads; standardize camelCase JSON (`pitchSize`, `peakHourRate`, `images`).
- **Dependencies:** `M01`, `M16`.
- **Testing & Acceptance Criteria:** Owner creates turf (hidden from public) -> Admin verifies -> appears in `GET /api/turfs`; matching user/turf coordinates succeed without PostgreSQL `acos` domain error.
- **Deliverables:** Verify endpoint + SQL query fixes + updated `TurfListingModel`.

---

## Prompt M05 — Turf Availability, Pricing & Slot Management (`BE-CoreBiz`)
- **Responsibilities:** Eliminate pricing rule mass-assignment IDOR, protect confirmed bookings from owner slot blocking, and harden DTO outputs.
- **Existing Analysis:** `PricingRuleController.addRule` binds raw `DynamicPricingRule` entity (IDOR overwrite risk) and returns raw entities with `LAZY` `turf`; `deleteRule` omits `rule.turf.id == turfId` check; `OwnerSlotController.toggleSlotBlock` returns raw `LAZY` entity and does not verify active `bookings` before blocking; overnight `open > close` windows fail silently.
- **Owned Files:** `turf/PricingRuleController.java`, `PricingRuleService.java`, `PricingRuleDto.java` (new), `turf/OwnerSlotController.java`, `AvailabilitySlotService.java`, `AvailabilitySlotDto.java`.
- **Required Improvements:** Create validated `DynamicPricingRuleDto` / request DTO; enforce server-assigned IDs & turf ownership on add/delete; return `AvailabilitySlotDto` cleanly from `toggleSlotBlock`; reject blocking (`409 Conflict`) when `BookingRepository` has active overlapping `CONFIRMED`/`PENDING` bookings; enforce `closingTime > openingTime` explicitly cleanly.
- **Dependencies:** `M01`, `M04`.
- **Testing & Acceptance Criteria:** Cross-owner pricing rule ID overwrite fails; blocking an already-booked slot returns `409`; toggling returns clean DTO JSON under `open-in-view=false`.
- **Deliverables:** Refactored controllers/services/DTOs + PG concurrency/IDOR tests.

---

## Prompt M06 — Booking Engine & Double-Booking Prevention (`BE-CoreBiz`, `FL-Cust`)
- **Responsibilities:** Decouple legacy `completeBooking` settlement side-effect, fix `CANCELLATION_REQUESTED` & settings policy, handle slot-edit resets, and settle unused Coupons.
- **Existing Analysis:** `BookingService.completeBooking:388-396` calls `generateSettlementForOwner(1st..today)`; `BookingService.java:474,810` hardcodes 2h window & penalizes owner-initiated cancels with customer tiers; `request-cancellation` leaves dead-end `CANCELLATION_REQUESTED`; `Coupon` classes are unused; Flutter `BookingScreen` reuses `_pendingBookingId` after user edits selected slots.
- **Owned Files:** `booking/BookingService.java`, `booking/BookingController.java`, `booking/Coupon*`, `solapur_turf_app/lib/features/booking/presentation/screens/booking_screen.dart`.
- **Required Improvements:** Remove `completeBooking` settlement invocation; read min cancel hours from `PlatformSettings` and grant 100% refund on owner cancellation; resolve or retire `request-cancellation`; clear `_pendingBookingId`/`_pendingResult` on slot toggle & deduplicate payment error snackbars; implement or remove dead `Coupon` code cleanly.
- **Dependencies:** `M05`, `M08`, `M13`, `M25`.
- **Testing & Acceptance Criteria:** Two bookings completed same day both settle in batch; editing slot after reservation generates fresh booking/order cleanly; `BookingConcurrencyAndPaymentPgTest` stays 100% green.
- **Deliverables:** Clean `BookingService` + `BookingScreen` state fix + PG & widget tests.

---

## Prompt M07 — Razorpay Full Online Payment System (`BE-CoreBiz`)
- **Responsibilities:** Align order creation types, unify dev sandbox keys, and close empty webhook replay gaps.
- **Existing Analysis:** `PaymentOrderRequest.java:27` allows `SUBSCRIPTION|TOURNAMENT_REGISTRATION` while `TransactionType` defines `OWNER_SUBSCRIPTION|TOURNAMENT_FEE` (observed live HTTP `400`); `processSuccessfulPayment` only handles `BOOKING_PAYMENT`; `application-dev.properties:28` uses `rzp_test_dev_placeholder` missing `PaymentService:227`'s `"rzp_test_replace_with_your_test_key"` sandbox trigger; missing `eventId`+`paymentId` webhook uses random UUID `eventKey`.
- **Owned Files:** `payment/PaymentOrderRequest.java`, `payment/PaymentService.java`, `payment/PaymentController.java`, `backend-springboot/src/main/resources/application-dev.properties` (coordinate with `M26` & `M17`).
- **Required Improvements:** Support unified transaction types & fulfillment across booking, owner subscription, and tournament fees; centralize `isSandboxPlaceholder(keyId)` across Payment/Refund/Owner services; hash raw webhook payload when `eventId` & `paymentId` are absent.
- **Dependencies:** `M06`.
- **Testing & Acceptance Criteria:** `POST /payments/create-order` succeeds for all valid `TransactionType`s; replaying signed webhook without event ID hits idempotency dedup; local dev works without `deploy/.env`.
- **Deliverables:** Unified payment order & sandbox service + PG webhook/order tests.

---

## Prompt M08 — Booking Cancellation & Refunds (`BE-FinSoc`)
- **Responsibilities:** Fix live HTTP `500` on Admin paginated refunds, validate refund DTOs, and handle Razorpay refund webhooks.
- **Existing Analysis:** `GET /api/refunds/admin/all?page=1&limit=20` crashed with **HTTP `500`** in live local test when optional `status`/`startDate`/`endDate` are `null` (`RefundRepository.findWithFilters`); `RefundController` inner DTOs omit `@NotNull`/`@NotBlank`; `getUserRefunds`/`getRefundStats` use inefficient in-memory queries; `refund.*` webhooks are ignored.
- **Owned Files:** `refund/RefundRepository.java`, `refund/RefundService.java`, `refund/RefundController.java`, `payment/PaymentService.java` (webhook `refund.*` dispatch hook coordinated with `BE-CoreBiz`).
- **Required Improvements:** Replace nullable `(:status IS NULL OR ...)` JPQL in `findWithFilters` with `JpaSpecificationExecutor<Refund>` or non-null bound predicates cleanly; add Jakarta validation + `@Valid` on `cancelRefund`; use count/page DB queries; dispatch `refund.processed`/`refund.failed` webhook updates to `RefundService`.
- **Dependencies:** `M01`, `M07`, `M16`.
- **Testing & Acceptance Criteria:** PG integration test + live probe calling `GET /api/refunds/admin/all` with `null` & filtered dates returns `200`; null `bookingId` returns `400`; signed refund webhook updates `PENDING` refund to `PROCESSED`.
- **Deliverables:** Fixed `RefundRepository`/`Service`/`Controller` + PG refund filter & webhook tests.

---

## Prompt M09 — Wallet & Historical Transaction Management (`BE-FinSoc`, `FL-Cust`)
- **Responsibilities:** Eliminate stranded-balance dead ends in the Wallet subsystem while honoring 100% online checkout on new bookings.
- **Existing Analysis:** `POST /api/wallets/topup` always blocks (`403`/`400`); `WalletService.debitFunds` has zero callers; `UserWalletScreen` hardcodes `₹500` top-up and reads `result['id']` directly from `/payments/create-order` without `['data']` unwrap (runtime `NoSuchMethodError`).
- **Owned Files:** `wallet/WalletController.java`, `wallet/WalletService.java`, `wallet/WalletTransactionType.java`, `solapur_turf_app/lib/features/profile/presentation/screens/user_wallet_screen.dart`, `wallet_provider.dart`.
- **Required Improvements:** Implement clean historical wallet ledger display + admin/user payout withdrawal request (or clearly remove dead top-up button and unused `WalletTransactionType`), fix JSON parsing, and enforce idempotent `debitFunds` audit refs if payout/withdrawal is enabled.
- **Dependencies:** `M08`, `M17`.
- **Testing & Acceptance Criteria:** Zero `403` broken interactive buttons or `NoSuchMethodError` in `UserWalletScreen`; wallet ledger integrity checks pass in `WalletServiceTest` & PG suite.
- **Deliverables:** Reconciled Wallet backend & Flutter screen + unit/widget tests.

---

## Prompt M10 — Customer Flutter Application (`FL-Cust`)
- **Responsibilities:** Build missing Reschedule flow, fix booking history bugs, eliminate mock sessions screen, and clean Customer UX defects.
- **Existing Analysis:** Zero UI for `PATCH /bookings/{id}/reschedule`; `BookingHistoryScreen` never sets `_cancelling = true` and `bookingId.substring(0, 8)` crashes on short IDs; `UserSessionsScreen` shows hardcoded iPhone/MacBook mocks; `TurfDetailScreen` shows inverted favorite SnackBar copy; `BookingScreen` `PopScope` calls `pop()` on ShellRoute `context.go`.
- **Owned Files:** `features/booking/presentation/screens/booking_history_screen.dart`, `booking_remote_datasource.dart`, `booking_repository*.dart`, `booking_provider.dart`, `features/profile/presentation/screens/user_sessions_screen.dart`, `features/turf/presentation/screens/turf_detail_screen.dart`.
- **Required Improvements:** Add Reschedule slot modal & datasource method (`PATCH /bookings/{id}/reschedule`); set `_cancelling = true` in `try/finally` + safe ID substring helper; back `UserSessionsScreen` with real `/auth/logout` "Sign Out All Devices" or honest session info; fix favorite SnackBar & `PopScope`.
- **Dependencies:** `M03`, `M04`, `M06`, `M08`, `M09`, `M17`.
- **Testing & Acceptance Criteria:** Widget tests for Reschedule flow, double-tap cancel spinner, short booking ID, and non-mock session UI pass under `flutter test`.
- **Deliverables:** Complete Customer UI flows + widget tests.

---

## Prompt M11 — Turf Owner Dashboard (`FL-B2B`)
- **Responsibilities:** Unlock multi-turf dynamic pricing, implement booking filters, preserve edit-turf images, and remove dead Owner profile tiles.
- **Existing Analysis:** `OwnerDashboardScreen:374` hardcodes `turfIds.first` for Dynamic Pricing; `OwnerBookingsScreen:124` shows `"Advanced filtering coming soon!"`; `OwnerProfileScreen:372-411` has 6 empty `onTap: () {}` links; `OwnerCreateTurfScreen(editTurf: ...)` hides existing turf images.
- **Owned Files:** `features/owner/presentation/screens/owner_dashboard_screen.dart`, `owner_dynamic_pricing_screen.dart`, `owner_bookings_screen.dart`, `owner_profile_screen.dart`, `owner_create_turf_screen.dart`.
- **Required Improvements:** Add turf dropdown selector in `OwnerDynamicPricingScreen`; add status/date filter chips in `OwnerBookingsScreen`; wire or remove the 6 dead `OwnerProfileScreen` tiles; render existing `imageUrls` cleanly in `OwnerCreateTurfScreen`.
- **Dependencies:** `M05`, `M13`, `M17`, `M26`.
- **Testing & Acceptance Criteria:** Zero coming-soon/empty `onTap` controls in Owner module; widget tests verify multi-turf switch and booking filters.
- **Deliverables:** Completed Owner screens + widget tests.

---

## Prompt M12 — Administrator Dashboard (`FL-B2B`)
- **Responsibilities:** Add Admin Turf Verification UI, fix settlement error handling & Approvals back navigation, and finish stub Admin controls.
- **Existing Analysis:** `AdminTurfManagementScreen` lacks `Verify Turf` toggle; `SettlementReportScreen:251` catches `AppException` instead of `DioException`; `AdminOwnerApprovalsScreen:44` calls `context.pop()` after `context.go`; `AdminBookingsScreen:68` & `AdminTournamentsScreen:67` have no-op AppBar icons; `AdminPushNotificationScreen` preview doesn't refresh on input change.
- **Owned Files:** `features/admin/presentation/screens/admin_turf_management_screen.dart`, `settlement_report_screen.dart`, `admin_owner_approvals_screen.dart`, `admin_bookings_screen.dart`, `admin_tournaments_screen.dart`, `admin_push_notification_screen.dart`, `admin_profile_screen.dart` (GoRouter navigation).
- **Required Improvements:** Wire `Verify` button calling `PUT /admin/turfs/{id}/verify`; fix `DioException` error handling + `context.go('/admin/dashboard')`; implement local search filter on `AdminBookingsScreen`, `onChanged: (_) => setState(() {})` on notification preview, and remove/wire dead settings icon cleanly.
- **Dependencies:** `M04-T01`, `M08-T01`, `M13`, `M17`, `M25`.
- **Testing & Acceptance Criteria:** Admin approves pending turf, filters bookings, sees clean error banners on settlement failures, and navigates back cleanly.
- **Deliverables:** Functional Admin UI + widget tests.

---

## Prompt M13 — Revenue, Commission & Settlements (`BE-FinSoc`, `FL-B2B`)
- **Responsibilities:** Align payout status enum across Owner/Admin UIs, eliminate N+1 queries, and clean redundant columns/stubs.
- **Existing Analysis:** `OwnerSettlementScreen` checks `'COMPLETED'` whereas backend enum & `SettlementReportScreen` use `'PROCESSED'`; `SettlementService.resolvePayoutMode` checks `"prod"` only (misses `"production"`); `processPendingSettlements` is dead 503 stub; duplicate columns exist on `Settlement`; settlement listing queries incur N+1 lookups.
- **Owned Files:** `settlement/SettlementService.java`, `settlement/SettlementController.java`, `settlement/Settlement.java`, `settlement/SettlementRepository.java`, `solapur_turf_app/lib/features/owner/presentation/screens/owner_settlement_screen.dart`.
- **Required Improvements:** Standardize `PROCESSED` in `OwnerSettlementScreen`; support `"prod"` / `"production"` in `resolvePayoutMode`; add `@PreAuthorize("hasRole('OWNER')")` on `getOwnerSettlements`; remove dead `processPendingSettlements` stub; batch/JOIN FETCH owner + user lookups.
- **Dependencies:** `M06-T02`, `M08`, `M16`.
- **Testing & Acceptance Criteria:** Processed settlement shows as `PROCESSED` / settled in both Admin and Owner UIs; batch queries remain `O(1)` per page.
- **Deliverables:** Clean `SettlementService` + synced Owner UI + PG & widget tests.


---

# Individual Developer Prompts (Part 2: M14–M26)

## Prompt M14 — Tournament & Team Management (`BE-FinSoc`, `FL-Cust`)
- **Responsibilities:** Repair broken Teams & Tournaments contracts, `LazyInitializationException`, privacy leaks, and bracket/payment logic (or cleanly feature-flag unfinished Tournament registration pending payment wiring).
- **Existing Analysis:** `TeamService.getMyTeams` throws `LazyInitializationException`; `GET /teams/{id}` leaks `inviteCode` to non-members; `createTeam` omits captain from `team_members`; `TeamRemoteDatasource` (`:24-26,49-51,61-63`) has inverted `ApiResponse` unwrap; `TeamDetailScreen` has 3 dead buttons + fake clipboard copy. `CreateTournamentScreen` posts to `'tournaments'` (no leading `/`) with wrong JSON keys; `TournamentDetailScreen` calls wrong `/tournaments/register` path + shows `"Registered teams list coming soon"`; `TournamentService` hardcodes creator UUID `11111111-...`, skips entry fees & locks, drops bye teams, treats draws as Team B wins, and returns raw `LAZY` `TournamentMatch` entities.
- **Owned Files:** `team/**`, `tournament/**`, `solapur_turf_app/lib/features/teams/**`, `solapur_turf_app/lib/features/tournaments/**`.
- **Required Improvements:** Add `@Transactional(readOnly=true)` + privacy-filtered `TeamDto`; use `SecureRandom` invite codes + add captain row; fix `res.data['data']` unwrap across `TeamRemoteDatasource`/`TournamentRemoteDatasource`; route all screens cleanly through datasources (no duplicated mappers); use authenticated creator userId, DTO match responses, fair bye/draw handling, and explicit fee/capacity locking.
- **Dependencies:** `M01`, `M03`, `M07`, `M17`.
- **Testing & Acceptance Criteria:** Non-empty `getMyTeams`, team creation/join/copy-code, tournament creation, registration, and 3/4/5-team brackets pass in PG + Flutter tests.
- **Deliverables:** Fully integrated Teams & Tournaments modules + PG & widget tests.

---

## Prompt M15 — Notifications, Email & OTP Services (`BE-FinSoc`, `FL-Cust`)
- **Responsibilities:** Wire FCM registration on interactive login/signup, prevent HTML email injection, redact token logs, and resolve in-app notification mocks.
- **Existing Analysis:** `notification_service.dart:61` prints raw FCM token; `auth_provider.dart` only updates FCM token on app startup restore, never on `login()`/`register()`; `EmailService` interpolates `userName`/`turfName`/`reason` unescaped into HTML emails; `notifications` DB table has zero entity/controller, while `UserHomeScreen` & `TurfBrowseScreen` show hardcoded mock notification sheets/snackbars.
- **Owned Files:** `notification/**`, `solapur_turf_app/lib/core/services/notification_service.dart`, `features/auth/presentation/providers/auth_provider.dart` (`updateFcmToken` trigger only), `features/user/presentation/screens/user_home_screen.dart` & `turf_browse_screen.dart` notification triggers.
- **Required Improvements:** Trigger `updateFcmToken()` after `login`/`register`; remove `print('FCM Token...')`; escape template parameters via `HtmlUtils.htmlEscape`; implement `Notification` entity + `GET /api/notifications/my` + `PATCH /read` (or remove mock sheet cleanly).
- **Dependencies:** `M02`, `M01`.
- **Testing & Acceptance Criteria:** Login triggers `PATCH /users/me/fcm-token`; `<script>` in booking/turf name escapes cleanly in Mailpit; Home notification sheet loads real DB notifications.
- **Deliverables:** Complete Notification/Email pipeline + Mailpit/unit/widget tests.

---

## Prompt M16 — PostgreSQL Database & Data Integrity (`DB-Eng`)
- **Responsibilities:** Establish safe Flyway cutover path for historical `turf_booking_db`, author `V4` performance indexes, fix N+1 queries, and remove incompatible legacy SQL files.
- **Existing Analysis:** `turf_booking_db` lacks `flyway_schema_history` (verified clean on `turf_audit_hist_db` copy in `3.628s`); `database/schema.sql` and `database/performance_indexes.sql` are incompatible with `V1`–`V3`; missing composite indexes (`turf_listings(city, is_active, is_verified)`, `dynamic_pricing_rules`, `reviews`, `wallet_transactions`, `refunds`, `bookings`, `revoked_access_tokens`); multiple N+1 and unbounded `findAll()` queries exist.
- **Owned Files:** `backend-springboot/src/main/resources/db/migration/V4__audit_indexes_and_cleanup.sql`, `database/staging_integrity_checks.sql`, repository `@EntityGraph`/`JOIN FETCH` queries (coordinated with service owners).
- **Required Improvements:** Create `V4__audit_indexes_and_cleanup.sql`; update `staging_integrity_checks.sql` (`EXPIRED` + partial refund semantics); add `@EntityGraph` / pagination caps across Booking/Settlement/User/Admin queries; execute approved local `turf_booking_db` baseline backup + migration drill.
- **Dependencies:** `M01`, `M08`.
- **Testing & Acceptance Criteria:** `V4` validates cleanly on empty `turf_test_db` and migrated historical DB; `EXPLAIN ANALYZE` shows index usage on city/pricing queries; Hibernate query count bounded per page.
- **Deliverables:** `V4` SQL migration + N+1/pagination fixes + PG verify pass.

---

## Prompt M17 — Backend APIs & Flutter Integration (`BE-Core`)
- **Responsibilities:** Enforce uniform `ApiResponse<T>` JSON envelopes, uniform 1-indexed pagination, and safe sorting allowlists across all REST endpoints.
- **Existing Analysis:** `WalletController` and `PaymentController` return raw DTOs/Maps (`verify` returns `200` on invalid sig); `GET /api/users` uses 0-indexed `page` & unvalidated `sort` (live HTTP `500` on invalid sort prop); `TournamentController.getMatches` & `PricingRuleController` return raw entities instead of DTOs.
- **Owned Files:** `wallet/WalletController.java`, `payment/PaymentController.java`, `user/UserController.java`, coordinated Flutter datasource adapters under `solapur_turf_app/lib/features/*`.
- **Required Improvements:** Wrap all responses in `ApiResponse<T>`; support safe 1-indexed pagination + `ALLOWED_SORT_FIELDS` whitelist on `UserController.getAllUsers`; align Flutter `admin_providers.dart` & `wallet_provider.dart` envelopes cleanly.
- **Dependencies:** `M01`, `M07`, `M09`.
- **Testing & Acceptance Criteria:** Contract tests check consistent `{success, message, data}` JSON envelope across endpoints; invalid `sort=` param returns `400` instead of `500`.
- **Deliverables:** Standardized REST API + updated Flutter callers + API contract tests.

---

## Prompt M18 — UI/UX & Responsive Design (`FL-Cust`, `FL-B2B`)
- **Responsibilities:** Eliminate Flutter controller disposal leaks, async `mounted` violations, build-time side-effects, and remaining catch bugs.
- **Existing Analysis:** `7` dialog/sheet `TextEditingController`s (`review_list_widget`, `admin_bookings`, `admin_profile`, `settlement_report`, `owner_bookings`, `owner_dynamic_pricing`, `owner_profile`) lack `.dispose()`; `12+` `ref.invalidate` / `ScaffoldMessenger` calls run post-`await` without `mounted` guards; `SystemChrome` and controller/load side-effects execute inside `build()`; `settlement_report_screen` & `create_tournament_screen` catch `on AppException` instead of `DioException`.
- **Owned Files:** Cross-feature screen lifecycle & controller cleanups coordinated strictly with `FL-Cust` and `FL-B2B`.
- **Required Improvements:** Wrap dialogs in helper StatefulWidgets or dispose controllers safely; guard all post-`await` `ref`/`context` access cleanly; migrate `SystemChrome` in `build()` to `AnnotatedRegion`; fix `DioException` catches extracting `e.error as AppException`.
- **Dependencies:** `M10`, `M11`, `M12`.
- **Testing & Acceptance Criteria:** Rapidly navigating away mid-request causes zero uncaught `StateError` exceptions; `flutter analyze --no-pub --fatal-infos` stays `0 issues`.
- **Deliverables:** Leak-free screen lifecycles + async disposal widget tests.

---

## Prompt M19 — Security & Access Control (`BE-Core`)
- **Responsibilities:** Harden rate-limiter concurrency/eviction, fail-closed env validation, and PII log/error sanitization.
- **Existing Analysis:** `RateLimitingFilter.resolveBucket` synchronizes globally and collapses all new IPs over `20,000` into one shared `overflowBucket`; `EnvironmentValidator` logs errors without aborting if default profile lacks `-Dspring.profiles.active=prod`; `EmailService`/`NotificationService`/`DatabaseBackupService` log plaintext emails & internal file paths; `OwnerService.renewSubscription` & `AdminController` return raw exception messages.
- **Owned Files:** `auth/RateLimitingFilter.java`, `config/EnvironmentValidator.java`, `common/PiiMaskingUtil.java` (new), `notification/EmailService.java`, `notification/NotificationService.java`, `turf/OwnerService.java` (error sanitization), `admin/AdminController.java` (error sanitization).
- **Required Improvements:** Replace `synchronized` map + `overflowBucket` with lock-free Caffeine `Cache<String, Bucket>` (`expireAfterAccess`, bounded weight); abort non-dev startup when critical secrets missing; mask emails (`a***@solapur.com`) in logs and sanitize API error details.
- **Dependencies:** `M01`, `M02`.
- **Testing & Acceptance Criteria:** Non-dev boot without valid secrets aborts startup; 25k unique IPs do not stall concurrent threads or lock valid local callers; logs omit raw PII emails.
- **Deliverables:** Hardened security filters/validators + unit/MockMvc security tests.

---

## Prompt M20 — Code Cleanup & Dependency Optimization (`DevOps`, `BE-Core`, `FL-Cust`)
- **Responsibilities:** Remove obsolete scripts/docs/SQL/dead code and execute verified safe minor/patch dependency bumps.
- **Existing Analysis:** Broken legacy scripts (`start-webhook-test.ps1`, `setup-monitoring.sh`, `validate-env.sh`, `run_backend.ps1`), drifted SQL (`database/schema.sql`, `performance_indexes.sql`), superseded docs (`SECURITY_AUDIT_*`, `backend-springboot/SECURITY.md`), dead Java classes/imports, 4 unused Flutter core files, 5 unused `pubspec.yaml` packages (`hooks_riverpod`, `flutter_hooks`, `connectivity_plus`, `lottie`, `shimmer`), deprecated `EncryptedSharedPreferences` / `Geolocator.getCurrentPosition()`, and outdated library versions exist.
- **Owned Files:** Listed obsolete scripts/docs, `backend-springboot/pom.xml`, `solapur_turf_app/pubspec.yaml`, unused imports/files across modules after `M01`–`M19`.
- **Required Improvements:** Delete obsolete scripts/docs/SQL cleanly (updating references if any); remove dead classes, `@Deprecated` methods, dead GoRouter routes (use GoRouter in `AdminProfileScreen`); bump `postgresql`, `jjwt`, `razorpay-java`, `dio`, `razorpay_flutter`, `geolocator` safely (`LocationSettings`).
- **Dependencies:** Clean after `M14`–`M19`.
- **Testing & Acceptance Criteria:** Zero unused imports/warnings in `mvn clean compile` and `flutter analyze --no-pub --fatal-infos`; all `mvn verify` + `flutter test` cases remain green.
- **Deliverables:** Pruned, cleanly dependency-updated local repo.

---

## Prompt M21 — Local Configuration & Application Startup (`DevOps`)
- **Responsibilities:** Fix AndroidManifest permissions/API level, fix `Dockerfile` Java 21 mismatch, and repair Linux `.sh` startup/stop & backup script parity.
- **Existing Analysis:** **CRITICAL:** `solapur_turf_app/android/app/src/main/AndroidManifest.xml` omits `INTERNET` and `POST_NOTIFICATIONS` (`targetSdk=34`); `backend-springboot/Dockerfile` runs JDK 17 vs Java 21 in `pom.xml`; `scripts/dev-start.sh` silently ignores timeouts & doesn't export `DB_USERNAME`/`DB_PASSWORD` cleanly; `dev-stop.*` leaves stale runtime `.local-dev/` files; `backup-restore-test.ps1` ignores `deploy/.env` and verifies only 7 tables.
- **Owned Files:** `solapur_turf_app/android/app/src/main/AndroidManifest.xml`, `build.gradle.kts`, `backend-springboot/Dockerfile` (local container consistency only), `scripts/dev-start.*`, `scripts/dev-stop.*`, `scripts/backup-restore-test.ps1`, `deploy/compose.dev.yaml`. *(Strictly NO Cloudflare/hosting/domain changes.)*
- **Required Improvements:** Add `<uses-permission android:name="android.permission.INTERNET"/>` + `POST_NOTIFICATIONS` + app label cleanly; target SDK `35` & externalize release keystore config; align `Dockerfile` to JDK 21; add strict fail-fast exit checks & Mailpit fallback in `.sh` scripts; clean temp runtime state on stop cleanly; verify all 20+ tables in `backup-restore-test`.
- **Dependencies:** None (Wave 1).
- **Testing & Acceptance Criteria:** Local APK build manifest includes `INTERNET`; `dev-start.ps1 -NoTunnel` + `dev-stop.ps1` leave zero stale state; `backup-restore-test` validates all tables with SHA-256 checksum.
- **Deliverables:** Solid zero-cost local startup, Android config & backup scripts.

---

## Prompt M22 — Automated, Manual & Integration Testing (`QA-Eng`)
- **Responsibilities:** Expand automated test suites to close all observed blind spots and execute end-to-end Android Emulator + physical Razorpay Test Mode verification.
- **Existing Analysis:** Current `13` backend + `17` Flutter tests missed live `GET /api/refunds/admin/all` HTTP `500`, `POST /auth/register` `ADMIN` `201`, `TeamService`/`ReviewService` non-empty LAZY bugs, `BadSort`/`BadUuid` 500s, and Flutter contract bugs; local host had `No emulators available` / `adb NOT_FOUND`.
- **Owned Files:** `backend-springboot/src/test/**`, `solapur_turf_app/test/**`, `solapur_turf_app/integration_test/**`, repeatable local E2E QA script.
- **Required Scenarios & Deliverables:** Add PG tests for every fixed `BUG-001..024` (including populated Teams, Reviews, Turf Verification, Pricing IDOR, Admin Refund filtering, Reschedule); add Flutter widget/contract tests; configure Android Studio AVD locally (`flutter emulators --create`) and run `flutter test integration_test/app_flow_test.dart -d <emulator>` + Customer/Owner/Admin manual walkthrough with Razorpay Test Mode & Mailpit.
- **Acceptance Criteria:** Zero `500` errors under negative fuzzing, 100% pass across Backend + Flutter unit/widget/integration tests + live emulator E2E checklist.

---

## Prompt M23 — Final Local Project Verification (`QA-Eng`, Lead)
- **Responsibilities:** Execute clean full-stack build, regression tests, local `k6` performance benchmark (~1,000 bookings/day simulation on `localhost:8080`), and fix CI instability (`cf65880` Backend failure) before sign-off.
- **Owned Files:** Verification runs, `tests/load/solapur-turf-load.js` (`localhost` only), updating final sign-off dashboard.
- **Required Commands & Criteria:** Clean execution of `mvn clean compile`, `mvn clean test`, `mvn clean verify`, `flutter clean`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`, `backup-restore-test`, local `k6` benchmark (`p95 < 400ms` browse / `< 800ms` booking, `0%` unexpected errors), and 3/3 green GitHub Actions CI jobs cleanly.
- **Deliverables:** Signed local completion sign-off & updated `FINAL_COMPLETION_REPORT.md`.

---

## Prompt M24 — Reviews, Ratings & File Storage (`BE-FinSoc`)
- **Responsibilities:** Fix review LAZY proxy failure, enforce booking-status eligibility for reviews, close upload streams cleanly, and cap turf gallery sizes.
- **Owned Files:** `turf/ReviewService.java`, `ReviewController.java`, `ReviewDto.java`, `turf/FileStorageService.java`, `TurfController.java` (`uploadTurfImages`).
- **Required Improvements:** Add `@Transactional(readOnly=true)` to `getTurfReviews` & confirm `permitAll` vs auth policy; allow reviews only from users with `CONFIRMED`/`COMPLETED` bookings (reject `CANCELLED`/`EXPIRED`); use `Integer` `@NotNull @Min(1) @Max(5)` on `ReviewDto.rating`; wrap `InputStream` in try-with-resources inside `FileStorageService`; enforce max `10` stored images per turf and drop duplicate validator call.
- **Dependencies:** `M01`, `M04`.
- **Testing & Acceptance Criteria:** Populated turf review list loads cleanly (`200`), cancelled-booking user rejected (`400/403`), uploading >10 turf images rejected cleanly (`400`).

---

## Prompt M25 — Audit Logs, Settings & Local Backups (`BE-FinSoc`)
- **Responsibilities:** Enforce `PlatformSettings.isMaintenanceMode` & validation bounds, unify audit log APIs, and harden `DatabaseBackupService` against hangs and stream leaks.
- **Owned Files:** `admin/PlatformSettings.java`, `admin/AdminService.java`, `admin/AdminController.java`, `admin/AuditLogService.java`, `admin/DatabaseBackupService.java`.
- **Required Improvements:** Add `@DecimalMin/@Min/@Max` validation on `PlatformSettings`; prevent silent boolean `false` overwrite on partial `PUT /admin/settings`; create maintenance-mode filter returning HTTP `503` for non-admin mutations when enabled; remove duplicate raw `/api/admin/audit-log` (use `AuditLogDto`); close Drive credentials `InputStream` cleanly, add `5-minute` `process.waitFor` timeout, return non-200 or explicit degraded status cleanly, add local retention pruning & mask raw paths/exceptions.
- **Dependencies:** `M01`, `M17`, `M21`.
- **Testing & Acceptance Criteria:** Negative commission rejected `400`; maintenance mode blocks booking `503` while allowing Admin; backup timeout/error returns clean sanitized response without leaked file handles.

---

## Prompt M26 — Owner Subscription & KYC Verification (`BE-Auth`, `FL-B2B`)
- **Responsibilities:** Unblock KYC upload for pending registered owners, align trial periods, add sandbox fallback for subscription renewal, and remove hardcoded Razorpay key in UI.
- **Owned Files:** `turf/OwnerController.java`, `turf/OwnerService.java`, `auth/AuthService.java`, `admin/AdminService.java` (trial constant alignment), `solapur_turf_app/lib/features/auth/data/models/auth_model.dart`, `features/owner/presentation/screens/owner_dashboard_screen.dart`.
- **Required Improvements:** Allow newly registered `PENDING` owners to upload KYC docs securely (e.g., short-lived scoped onboarding token or multipart signup step) and make `AuthResponseModel` tokens nullable so pending registration never throws `TypeError`; align 30-day trial consistently (`TimeProvider`); add `@Scheduled` trial/subscription expiry job; mirror sandbox order creation fallback in `OwnerService.createSubscriptionOrder` cleanly; use `AppConstants.razorpayKeyId` in `OwnerDashboardScreen`.
- **Dependencies:** `M02`, `M03`, `M07`.
- **Testing & Acceptance Criteria:** End-to-end flow: Register Owner -> Upload PAN/GST/Lease docs -> Admin inspects docs & approves (30-day trial starts) -> Owner logs in -> Subscription renewal creates test order cleanly.
