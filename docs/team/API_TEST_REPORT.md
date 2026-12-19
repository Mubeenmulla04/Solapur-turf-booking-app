# Local API Test Report — Solapur Turf Booking App

All tests below were executed locally against `http://127.0.0.1:8080/api` (`dev` profile + Flyway + Mailpit `127.0.0.1:1025`/`8025` + PostgreSQL 17 `turf_dev_db`) AND via `@SpringBootTest` + MockMvc (`pgtest` profile on `turf_test_db`).

---

## 1. Automated Backend Suite (`.\mvnw.cmd -B clean verify`)

- **Command:** `.\mvnw.cmd -B clean verify -DskipTests=false` (Java `21.0.7`)
- **Outcome:** **`Tests run: 13, Failures: 0, Errors: 0, Skipped: 0`** (`BUILD SUCCESS`, `03:39 min`)
  - `AuthAndSecurityPgTest`: `2/2` passed
  - `BookingConcurrencyAndPaymentPgTest`: `4/4` passed (`100` concurrent threads -> `1` booked, `99` rejected)
  - `RefundWalletSettlementPgTest`: `2/2` passed
  - `SolapurTurfBackendApplicationTests`: `1/1` passed
  - `WalletServiceTest`: `4/4` passed

---

## 2. Live Local HTTP Functional & Negative Failure Probes (`local_functional_audit.ps1`)

| Test Scenario | Endpoint / Method | Observed Result | Verdict |
|---|---|---|---|
| API Health & OpenAPI Docs | `GET /api/health`, `GET /v3/api-docs` | `200 UP`, OpenAPI `81,485` bytes | **PASS** |
| Customer Registration & Duplicate Guard | `POST /api/auth/register` (`USER`) | `201` then `409 Conflict` | **PASS** |
| Public `ADMIN` Role Self-Registration Probe | `POST /api/auth/register` (`"role":"ADMIN"`) | **HTTP `201` + signed `accessToken`** (`401` on use because `isActive=false`) | **FAIL (`BUG-004`)** |
| Invalid Password / Bad JWT / Refresh-as-Access | `/auth/login`, `/auth/me` | `401` / `401` / `401` | **PASS** |
| Role-Based Authorization (RBAC) | `Cust->Admin`, `Cust->OwnerSettle`, `Owner->Admin` | `403` / `403` / `403` | **PASS** |
| Password Reset Email -> Mailpit | `POST /api/auth/forgot-password/request` | `200`, Mailpit captured `total=1` email | **PASS** |
| Unknown Email User Enumeration Probe | `POST /api/auth/forgot-password/request` | Returned **HTTP `404`** (leaks email existence) | **FAIL (`BUG-015`)** |
| OTP Wrong-Attempt Brute Force (`1..6`) | `POST /api/auth/forgot-password/reset` | `400, 429, 429, 429, 429, 429` (shared `reset` 3/hr bucket blocks attempt #2+) | **PARTIAL (`BUG-015`)** |
| Turf Discovery, Slots & Quote | `GET /api/turfs`, `/slots/available`, `POST /bookings/quote` | `200`, `17` slots, `200` | **PASS** |
| Full-Online Enforcement & Contention | `POST /api/bookings` (`CASH` vs `FULL_ONLINE` + same key + overlap) | `400` on `CASH`, `201` on `FULL_ONLINE`, idempotent `True`, `409` overlap | **PASS** |
| Cancellation & Customer Refunds | `PATCH /api/bookings/{id}/cancel`, `GET /api/refunds/my-refunds` | `200` / `200` | **PASS** |
| Owner Endpoints & Slot Blocking | `/owners/me`, `/turfs/owner/my-turfs`, `toggle-block`, `BookOnBlocked`, `stats`, `settlement/owner` | `200` across owner reads, **`409`** when booking blocked slot | **PASS** |
| Admin Core Endpoints (`stats`, `revenue`, `settings`, `pending`, `turfs`, `exceptions`, `generate`, `audit-logs`) | `/api/admin/**`, `/api/payments/exceptions`, `/api/settlement/generate` | All **`200`** | **PASS** |
| **Admin All Refunds Paginated Query** | `GET /api/refunds/admin/all?page=1&limit=20` | **HTTP `500 Internal Server Error`** (nullable filter typing in `RefundRepository.findWithFilters` when DB has refund rows) | **FAIL (`BUG-001`)** |
| Subscription Payment Order Type Mismatch | `POST /api/payments/create-order` (`"SUBSCRIPTION"`) | **HTTP `400`** (regex disagrees with `TransactionType.OWNER_SUBSCRIPTION`) | **FAIL (`BUG-010`)** |
| Wallet Topup Stub Probe | `POST /api/wallets/topup` (`{"amount":500}`) | **HTTP `400`** (returns 400 on request validation / 403 disabled stub) | **INCOMPLETE (`BUG-011`)** |
| Invalid Sort / Invalid Path UUID | `GET /api/users?sort=nonExistentProp`, `GET /api/teams/not-a-uuid` | **HTTP `500`** / **HTTP `500`** (missing `IllegalArgumentException`/`PropertyReferenceException` handler) | **FAIL (`BUG-014`)** |
| Teams & Reviews Empty vs Non-Empty Probe | `GET /api/teams/my-teams`, `GET /api/reviews/turf/{id}` | `200` on empty tables *(code audit proves `LazyInitializationException` under non-empty rows)* | **UNTESTED NON-EMPTY (`BUG-007`)** |

---

## 3. GitHub Actions CI Parity Observation

- Earlier commit `5c272f6` Run `49522596952` passed all 3 jobs (`Backend`, `Flutter`, `Trivy`).
- Latest commit `cf65880` Run `49565261748` failed the `Backend Build, Flyway & PostgreSQL Tests` job on `ubuntu-latest` in `28s` before uploading Surefire reports (`Flutter` and `Trivy` passed). Requires root-cause diagnosis & CI stabilization before sign-off.
