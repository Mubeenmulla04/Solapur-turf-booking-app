# Cross-Module Integration Test Report (Local Environment)

This report verifies end-to-end interactions across backend modules, local PostgreSQL, local Mailpit, and Flutter client integration points.

---

## 1. Verified Cross-Module Workflows

### Customer Booking Core Workflow (`Auth -> Turf -> Slots -> Quote -> Book -> Cancel -> Refunds`)
- **Backend + DB + Mailpit Status:** **PASSED cleanly (steps implemented & verified live)**
  - Customer registers / logs in -> discovers turfs (`GET /api/turfs`) -> fetches available slots (`17` slots, dynamic price) -> gets server quote (`POST /api/bookings/quote`) -> creates `FULL_ONLINE` reservation (`201`, idempotent retry returns identical `bookingId`, overlapping/blocked/legacy-cash requests rejected with `409`/`400`) -> cancels booking (`200`) -> verifies refund entry appears in `GET /api/refunds/my-refunds` (`200`).
  - **Email Integration (`Mailpit`):** Forgot password request delivered email into Mailpit (`127.0.0.1:8025`, `total=1`).
  - **Payment Failure / Retry / Delayed Webhook / Duplicate Webhook:** Verified in `BookingConcurrencyAndPaymentPgTest` against PostgreSQL 17.
- **Cross-Module Gaps Found:**
  1. **Reschedule Gap:** `PATCH /api/bookings/{id}/reschedule` exists on backend, **zero UI exists in Flutter**.
  2. **`CANCELLATION_REQUESTED` Dead End:** `POST /api/bookings/{id}/request-cancellation` puts booking into status without an Admin/Owner approval/rejection workflow.
  3. **Admin Refund List Crash:** Customer cancellation writes a `Refund` row, and then Admin `GET /api/refunds/admin/all?page=1&limit=20` crashes with **HTTP `500`** (`RefundRepository.findWithFilters` nullable filter bug), breaking `AdminRefundsScreen`!

### Owner Operations Workflow (`Login -> Turf -> Slots Block -> Receive Contention -> Analytics -> Settlements`)
- **Backend + DB Status:** **PARTIAL (Slot block + analytics pass; onboarding deadlocked & settlement status mismatch)**
  - Verified live: `GET /api/owners/me` (`200`), `GET /api/turfs/owner/my-turfs` (`200`), `GET /api/owner/slots/all` (`200`), `POST /api/owner/slots/toggle-block` (`200`) -> customer booking onto blocked slot blocked (`409`) -> unblock (`200`) -> `GET /api/bookings/owner-stats` (`200`), `GET /api/settlement/owner` (`200`).
- **Cross-Module Breaks Found:**
  1. **New Turf Onboarding Deadlock:** Owner creates turf (`POST /api/turfs` -> `isVerified=false`), **no Admin endpoint or UI exists to verify it (`isVerified=true`)**, so new owner turfs never appear in public customer search.
  2. **Booking Complete -> Settlement Regression:** `BookingService.completeBooking` still invokes legacy `generateSettlementForOwner(1st..today)` skipping 2nd same-day completions.
  3. **Settlement Status Enum Mismatch:** `OwnerSettlementScreen` displays paid payouts only if `status == 'COMPLETED'`, whereas `SettlementReportScreen` (Admin) checks/sets `'PROCESSED'`.
  4. **Slot Blocking vs Confirmed Bookings:** `AvailabilitySlotService.toggleSlotBlock` checks `availability_slots` only and allows blocking slots with active `CONFIRMED` bookings.
  5. **Subscription Order Creation Broken:** Calling `POST /api/payments/create-order` with `SUBSCRIPTION` fails `400` regex vs `TransactionType.OWNER_SUBSCRIPTION`.

### Admin Governance Workflow (`Login -> Users -> Owners -> Settings -> Settlements -> Exceptions -> Audit`)
- **Backend + DB Status:** **PARTIAL (Core reads pass; Refunds & Turf Approval & Sort broken)**
  - Verified live: `GET /api/admin/stats`, `revenue`, `settings`, `owners/pending`, `turfs`, `payments/exceptions`, `POST /api/settlement/generate`, `GET /api/admin/audit-logs/recent` all returned `200`.
  - **Broken:** `GET /api/refunds/admin/all` returned **`500`**; `GET /api/users?sort=...` invalid sort returned **`500`**; Admin `SettlementReportScreen` catches `AppException` instead of `DioException`; `AdminDashboardScreen` navigates to `AdminOwnerApprovalsScreen` via `context.go`, where back button calls `context.pop()`.

### Teams, Tournaments, Wallet & Notifications Cross-Module Workflows
- **Status:** **BROKEN / INCOMPLETE Across Both Layers**
  - Teams: Inverted `ApiResponse` unwrap in Flutter `TeamRemoteDatasource` + `LazyInitializationException` in `TeamService.getMyTeams`.
  - Tournaments: Missing `/` in `CreateTournamentScreen` (`'tournaments'`), wrong `/tournaments/register` route, unimplemented `TournamentService` logic (hardcoded `creatorId`, skipped fees, dropped byes).
  - Wallet: Disconnected closed loop (refunds credit wallet / `/wallets/topup` returns 403 / `UserWalletScreen` fails order unwrap / zero spend/withdraw mechanism).
  - Notifications: `notifications` table unused, FCM token omitted on login, UI bells use static mock lists.

---

## 2. Restart Persistence & Failure Resilience Summary

- **Backend Restart During Operations:** Verified live — customer `POST /api/auth/logout` returned `200`; `/api/auth/me` returned `401` before restart; after `.\scripts\dev-stop.ps1` + `.\scripts\dev-start.ps1 -NoTunnel`, `/api/auth/me` **still returned `401`**, proving PostgreSQL `revoked_access_tokens` survives restarts.
- **Unverified End-to-End Physical Client Runs:** Android emulator / physical handset interactive E2E (`flutter test integration_test/app_flow_test.dart -d <device>` and live Razorpay SDK sheet UI) could not run because `flutter emulators` (`No emulators available`) and `adb` (`NOT_FOUND`) are unavailable in this workstation environment.
