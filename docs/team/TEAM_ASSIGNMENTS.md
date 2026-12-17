# Team Work Distribution & Module Assignments

**Parallel Execution Model:** Independent domain/feature ownership avoids merge conflicts across 9 specialized team roles.  
**Exact Task Status Legend Used Throughout:** `Not Started`, `In Progress`, `Implemented but Untested`, `Testing`, `Failed`, `Blocked`, `Code Review`, `Verified Complete`. *(Complete per-task metadata is also exported in [`TASK_TRACKER.csv`](./TASK_TRACKER.csv).)*

---

## Team Role Roster

| Role Code | Specialization | Exclusive Code Ownership Boundaries |
|---|---|---|
| **BE-Core** | Lead Java/Spring Architect | `common/`, `config/SecurityConfig.java`, `config/EnvironmentValidator.java`, `auth/RateLimitingFilter.java` |
| **BE-Auth** | Backend Identity & Onboarding Dev | `auth/`, `user/` (`User*`), `turf/Owner*` |
| **BE-CoreBiz** | Backend Discovery, Booking & Razorpay Dev | `turf/` (`Turf*`, `Slot*`, `Pricing*`), `booking/`, `payment/` |
| **BE-FinSoc** | Backend Financial & Social Modules Dev | `refund/`, `wallet/`, `settlement/`, `team/`, `tournament/`, `notification/`, `admin/` |
| **DB-Eng** | PostgreSQL & Flyway Engineer | `src/main/resources/db/migration/`, `database/`, repository query tuning |
| **FL-Cust** | Flutter Customer & Core App Dev | `core/`, `features/auth/`, `features/user/`, `features/turf/`, `features/booking/`, `features/profile/`, `features/reviews/`, `features/teams/`, `features/tournaments/` |
| **FL-B2B** | Flutter Owner & Admin Panel Dev | `features/owner/`, `features/admin/`, `router/app_router.dart` (coordinator-reviewed) |
| **DevOps** | Local Tooling, Android Manifest & Hygiene | `scripts/`, `deploy/`, `.github/`, `backend-springboot/Dockerfile`, `solapur_turf_app/android/`, `solapur_turf_app/pubspec.yaml`, root cleanup |
| **QA-Eng** | Senior QA & Test Automation Engineer | `src/test/**`, `solapur_turf_app/test/**`, `integration_test/**`, `tests/load/**` |

---

## Consolidated Assignment Matrix (`M01`–`M26`)

| Module | Owner | Task IDs | Current State Summary | Est. Effort | Primary Blocker / Gap Solved |
|---|---|---|---|---:|---|
| **M01** Architecture & Deps | **BE-Core** | `M01-T01`..`T03` | `In Progress` (`T02` Done/`Code Review` partial, `T01`/`T03` `Failed`/`Not Started`) | 0.75 d | Add `IllegalArgumentException` 400 handler; move `h2` to `test` scope; remove stale `.env` load |
| **M02** Auth & OTP | **BE-Auth** | `M02-T01`..`T05` | `Failed` on role signup (`BUG-004`), DB refresh bypass (`BUG-005`), OTP enumeration/lock/429 (`BUG-015`) | 1.50 d | Restrict `ADMIN` signup; lock/hash OTP; split request/reset buckets; enforce refresh DB hit |
| **M03** User Profile | **BE-Auth** / **FL-Cust** | `M03-T01`..`T03` | `In Progress` (metadata email lost on restart; unused `bio`/`city` DTO fields) | 0.75 d | Align `UpdateUserProfileRequest`, persist email/phone in `TokenStorage`, fix `UserPreferencesScreen` |
| **M04** Turf Discovery | **BE-CoreBiz** / **FL-Cust** | `M04-T01`..`T03` | `Failed` (`isVerified` admin verify missing — `BUG-002`; key casing mismatch) | 1.00 d | Add `PUT /api/admin/turfs/{id}/verify`; SQL subscription filter + `acos` clamp; align model keys |
| **M05** Slots & Pricing | **BE-CoreBiz** | `M05-T01`..`T03` | `Failed` (raw entity IDOR + LAZY crash — `BUG-006`/`BUG-007`; confirmed booking block check missing) | 1.00 d | Use Pricing DTO + turf check; `toggleSlotBlock` confirmed-booking check; overnight hour validation |
| **M06** Booking Engine | **BE-CoreBiz** / **FL-Cust** | `M06-T01`..`T04` | `Testing` / `In Progress` (core concurrency `Verified Complete`; reschedule UI/cancel-req/settlement-hook gaps) | 1.50 d | Remove `completeBooking` settlement call; fix `CANCELLATION_REQUESTED` + settings window; clear pending slot state |
| **M07** Razorpay Payments | **BE-CoreBiz** | `M07-T01`..`T03` | `Failed` (`PaymentOrderRequest` `SUBSCRIPTION` `400` mismatch — `BUG-010`) | 0.75 d | Sync enum/regex, support subscription/tournament verify, unify sandbox test key check |
| **M08** Cancellations & Refunds | **BE-FinSoc** | `M08-T01`..`T03` | `Failed` (**Live `GET /api/refunds/admin/all` returns HTTP `500`** — `BUG-001`) | 1.00 d | Fix nullable PG JPQL query; `@Valid` refund DTOs; handle `refund.*` webhooks |
| **M09** Wallet & Ledger | **BE-FinSoc** / **FL-Cust** | `M09-T01`..`T02` | `Blocked` / `Failed` (`topup` 400/403 stub, `UserWalletScreen` unwrap bug, `debitFunds` unused — `BUG-011`) | 1.00 d | Finalize closed-loop wallet policy (refund ledger + withdrawal OR hide top-up stub cleanly) |
| **M10** Customer Flutter App | **FL-Cust** | `M10-T01`..`T04` | `In Progress` (reschedule UI `Not Started`, `_cancelling` spinner/ID crash/mock sessions — `BUG-012`/`023`) | 1.50 d | Add Reschedule sheet, fix `_cancelling` & short IDs, replace mock Sessions/Favorite feedback |
| **M11** Owner Dashboard | **FL-B2B** | `M11-T01`..`T03` | `In Progress` (slots & stats working; multi-turf pricing & 6 dead profile links — `BUG-023`) | 1.00 d | Turf dropdown for pricing rules, working filter drawer, clean dead profile tiles |
| **M12** Admin Dashboard | **FL-B2B** | `M12-T01`..`T03` | `Failed` (`AdminRefundsScreen` hits backend `500`; no Verify Turf button; `AppException` catch bug — `BUG-001`/`002`/`013`) | 1.00 d | Wire Verify Turf UI; fix `DioException` catch; implement Admin Bookings search & push preview |
| **M13** Settlements | **BE-FinSoc** / **FL-B2B** | `M13-T01`..`T02` | `Failed` (`'COMPLETED'` vs `'PROCESSED'` mismatch — `BUG-013`; dead 503 stub) | 0.75 d | Standardize `'PROCESSED'`, `"production"` profile check, drop N+1 & dead stub |
| **M14** Teams & Tournaments | **BE-FinSoc** / **FL-Cust** | `M14-T01`..`T04` | `Failed` (inverted Flutter unwrap, `'tournaments'` path bug, LAZY crash, broken brackets — `BUG-007`/`008`/`009`) | 2.50 d | Fix unwrap/paths/contracts + tournament fees/byes/draws (or feature-flag MVP) |
| **M15** Notifications & Email | **BE-FinSoc** / **FL-Cust** | `M15-T01`..`T03` | `Implemented but Untested` / `Not Started` (Mailpit OTP works; FCM login/entity missing — `BUG-020`) | 1.00 d | Register FCM at login; HTML-escape emails; wire or drop static notification bell |
| **M16** PostgreSQL & Migrations | **DB-Eng** | `M16-T01`..`T03` | `Testing` / `In Progress` (`turf_dev_db` / `turf_test_db` & `hist_copy` verified; `V4` indexes & `schema.sql` cleanup left) | 1.25 d | Baseline `turf_booking_db` safely; add `V4` composite indexes; EntityGraph/pagination; remove drifted SQL |
| **M17** API Contracts | **BE-Core** | `M17-T01`..`T02` | `Failed` (1-indexed vs 0-indexed `/users`, `sort=` 500, raw map responses in `Wallet`/`Payment` — `BUG-014`) | 0.75 d | Standardize `ApiResponse<T>`, 1-indexed pagination & sort allowlist |
| **M18** UI/UX Lifecycle | **FL-Cust** / **FL-B2B** | `M18-T01`..`T02` | `In Progress` (`7` undisposed dialog controllers, `12+` missing `mounted` checks) | 0.75 d | Add `dispose()` & `mounted` guards cleanly, use `AnnotatedRegion` |
| **M19** Security Hardening | **BE-Core** | `M19-T01`..`T03` | `In Progress` (headers/CORS good; `RateLimitingFilter` lock/overflow & validator non-dev fallback left — `BUG-017`) | 0.75 d | Caffeine per-IP buckets, fail-fast secrets outside dev, redact email/path logs |
| **M20** Cleanup & Deps | **DevOps** | `M20-T01`..`T03` | `Not Started` (obsolete scripts, stale root docs, unused packages & outdated libs remain) | 0.75 d | Delete legacy scripts/docs, remove unused imports/classes/packages, safe dep bumps |
| **M21** Local Setup & Android | **DevOps** | `M21-T01`..`T03` | `Failed` (`Dockerfile` JDK 17 — `BUG-018`; **`main/AndroidManifest.xml` missing `INTERNET`** — `BUG-003`; `.sh` parity gaps) | 1.00 d | Fix AndroidManifest `INTERNET` + `targetSdk 35`, fix `Dockerfile` JDK 21, repair `.sh`/stop/backup scripts |
| **M22** Automated & E2E QA | **QA-Eng** | `M22-T01`..`T04` | `In Progress` (`13` BE + `17` FL pass; missing non-empty team/review/refund-filter PG tests + emulator UI E2E) | 1.50 d | Expand PG + Flutter test coverage and run full AVD/USB Android emulator E2E |
| **M23** Final Local Verify | **QA-Eng** | `M23-T01`..`T02` | `Not Started` (final sign-off gated on M01–M22 + CI `cf65880` Backend failure resolution) | 0.50 d | Execute clean `mvn` + `flutter` + local `k6` + CI green verification |
| **M24** Reviews & Files *(Discovered)* | **BE-FinSoc** | `M24-T01`..`T02` | `Failed` (`ReviewService.getTurfReviews` LAZY failure — `BUG-007`; unclosed upload streams) | 0.50 d | `@Transactional` + DTO on reviews, booking-status guard, try-with-resources & max-image limit |
| **M25** Admin Audit & Backups *(Discovered)* | **BE-FinSoc** | `M25-T01`..`T02` | `In Progress` (backup works locally; timeout/stream/maintenance-mode/audit dup gaps — `BUG-021`) | 0.75 d | Honor `isMaintenanceMode`, add `@Valid` settings, backup timeout & close stream |
| **M26** Owner KYC & Subscriptions *(Discovered)* | **BE-Auth** / **FL-B2B** | `M26-T01`..`T02` | `Failed` (pending owner KYC upload blocked; `AuthResponseModel` crash risk; trial 30 vs 60d — `BUG-019`) | 0.75 d | Pending owner KYC upload flow, nullable signup tokens, align 30-day trial + sandbox order |

**Total Estimated Remaining Effort (Local 100% Completion):** ~**28.0 Developer-Days** serially (exact sum of `TASK_TRACKER.csv`), or **~5–6 Calendar Days** with **5–6 parallel developers** across Waves 1–4.

---

## Detailed Task Cards & Mandatory Verification Gates

Every task row in [`TASK_TRACKER.csv`](./TASK_TRACKER.csv) carries all 16 required fields (Task ID, Module & Feature, Assigned Role, Status, Files, Existing Problems, Required Improvements, Dependencies, Priority, Effort, Expected Output, Acceptance Criteria, Mandatory Test Cases, Observed Test Results, Completion %, Reviewer & Verification Status). Below are critical-path highlights:
- **`M08-T01` (`BUG-001`):** *Fix `RefundRepository.findWithFilters` nullable parameters* -> Mandatory test: call `GET /api/refunds/admin/all?page=1&limit=20` against PostgreSQL 17 with committed refund rows -> **must return HTTP `200`** (currently **Failed: HTTP `500`**).
- **`M04-T01` (`BUG-002`):** *Add Admin Turf Verification (`PUT /api/admin/turfs/{id}/verify`)* -> Mandatory test: owner creates turf (`isVerified=false`, absent from `GET /api/turfs`) -> admin verifies (`isVerified=true`) -> customer sees turf in `GET /api/turfs` (**Currently Missing: 0%**).
- **`M21-T01` (`BUG-003`):** *Add `INTERNET` + `POST_NOTIFICATIONS` to `main/AndroidManifest.xml` & `targetSdk 35`* -> Mandatory test: `flutter build apk --debug` & manifest merged XML check confirms `INTERNET` present in release/main manifest (**Currently Failed**).
- **`M02-T01`..`T04` (`BUG-004`/`005`/`015`):** *Harden public signup, refresh DB validation & OTP* -> Mandatory test: `POST /api/auth/register` with `"role":"ADMIN"` returns `400/403` (currently **`201`**); unknown forgot-password email returns `200` (currently **`404`**); 5 wrong OTP attempts stay `400` without premature `429` (**Currently Failed/Partial**).
- **`M22-T04`:** *Android Emulator / USB Device Interactive E2E (`flutter test integration_test/app_flow_test.dart -d <emulator>`)* -> Mandatory test: full Customer, Owner, and Admin visual navigation + Razorpay Test Mode sheet launch (**Currently Blocked: `No emulators available` / `adb: NOT_FOUND`**).
