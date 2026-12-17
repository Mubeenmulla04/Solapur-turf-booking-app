# API Inventory & Contract Matrix (Verified Baseline)

Every controller path under `/api` (plus Spring Security URL matchers and Flutter consumer alignment) audited in Phase 00:

## 1. Verified Working Contracts
- `AuthController` (`/api/auth`): `/register` *(fix role=ADMIN)*, `/login`, `/refresh`, `/logout`, `/me`, `/change-password`, `/forgot-password/request` *(fix 404 user enum)*, `/forgot-password/reset` *(fix shared 3/hr bucket)*
- `TurfController` (`/api/turfs`): `GET /turfs`, `/{id}` *(guard verified)*, `/owner/my-turfs`, `POST/PUT/DELETE/PATCH`, `POST /{id}/images`
- `SlotController` & `OwnerSlotController`: `GET /api/slots/available` *(guard verified)*, `GET /api/owner/slots/all`, `POST /api/owner/slots/toggle-block` *(returns LAZY entity -> needs DTO + booking conflict check)*
- `BookingController` (`/api/bookings`): `POST /quote`, `POST /` (`FULL_ONLINE`), `GET /{id}`, `GET /my-bookings`, `GET /` (`ADMIN`), `GET /owner-bookings`, `GET /owner-stats`, `GET /owner-analytics`, `PATCH /{id}/confirm`, `PATCH /{id}/complete` *(decouple settlement call)*, `PATCH /{id}/cancel`, `PATCH /{id}/reschedule` *(needs Flutter UI)*
- `RefundController` (`/api/refunds`): `GET /my-refunds` (`200`), `GET /booking/{id}`, `POST /request`, `PATCH /{id}/process`, `POST /{id}/reconcile`, `PATCH /{id}/cancel`, `GET /admin/all` *(**HTTP 500 LIVE BUG-001**)*, `GET /admin/stats`
- `SettlementController` (`/api/settlement`): `GET /pending`, `/admin/all`, `/owner` (`COMPLETED` vs `PROCESSED` Flutter mismatch), `POST /generate`, `POST /{id}/mark-processed`
- `AdminController` (`/api/admin`): `/stats`, `/revenue`, `/notifications/broadcast`, `/settings`, `/audit-log` *(dup)*, `/backups/trigger`, `/turfs`, `PUT /turfs/{id}/status`, `PUT /turfs/{id}/featured`, **missing `PUT /turfs/{id}/verify`**, `/owners/pending`, `/owners/{id}/approve|reject`, `POST /bookings/{id}/refund`
- `AdminAuditLogController` (`/api/admin/audit-logs/**`), `FileController` (`/api/files/{type}/{id}/{fileName}`), `HealthController` (`/api/health`)

## 2. Broken / Mismatched API Contracts
1. `PaymentOrderRequest.transactionType` regex vs `TransactionType` enum -> HTTP `400` on `SUBSCRIPTION` / `OWNER_SUBSCRIPTION` / `TOURNAMENT_FEE`.
2. `TeamRemoteDatasource` + `TeamDetailScreen` unwrap outer `ApiResponse` backward on `GET /teams/{id}`, `POST /teams`, `POST /teams/join`.
3. `CreateTournamentScreen` posts `'tournaments'` (no leading `/`) with mismatched `entryFee`/`prizePool` vs `entryFeePerTeam`/`prizePoolWinner`.
4. `TournamentDetailScreen` calls `POST /tournaments/register` instead of `POST /tournaments/{id}/register`.
5. `UserWalletScreen` calls `POST /payments/create-order` expecting raw `result['id']`, while `POST /api/wallets/topup` returns `400`/`403`.
6. `UserController.getAllUsers` uses 0-indexed `page`/`size` + raw `sort` (`500` on unknown property) while all other endpoints use 1-indexed `page`/`limit`.
7. `OwnerSettlementScreen` expects `'COMPLETED'`; backend & Admin UI use `'PROCESSED'`.
8. `PricingRuleController` binds/returns raw JPA entity (`DynamicPricingRule`), allowing IDOR & proxy failure.
