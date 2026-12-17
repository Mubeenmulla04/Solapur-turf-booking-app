# Performance Benchmark Report — Solapur Turf Booking App

> **Important Scope Disclaimer:** All load measurements below were executed locally using `k6` (`tests/load/solapur-turf-load.js`) directly against `http://127.0.0.1:8080` (`dev` profile, local Windows PostgreSQL 17, `APP_RATE_LIMIT_GENERAL_PER_MINUTE=20000` so loopback VUs were not throttled by per-IP rate limiting). **Per project rules, Cloudflare Quick Tunnel was NOT load-tested, and local loopback numbers must not be cited directly as multi-region production capacity guarantees.**

---

## 1. Benchmark Profile & Target Workload

- **Business Target:** ~1,000 bookings/day peak simulation plus high read-heavy turf/slot discovery traffic (~25:8 browse-to-booking VU ratio).
- **Script:** [`tests/load/solapur-turf-load.js`](../tests/load/solapur-turf-load.js)
  - `browse_discovery`: Ramping up to **25 concurrent VUs** over 45s calling `GET /api/turfs` and `GET /api/slots/available`.
  - `booking_peak`: **8 concurrent VUs** for 35s contending on overlapping `(turfId, bookingDate, slot)` windows via `POST /api/bookings` (`FULL_ONLINE`, max 33 total concurrent VUs).
- **Thresholds Defined:** `http_req_duration p95 < 600ms`, `browse_latency_ms p95 < 400ms`, `booking_latency_ms p95 < 800ms`, `unexpected_errors rate < 1%`.

---

## 2. Observed `k6` Results (`dev` Profile -> `127.0.0.1:8080`, Post-V4 Tuning `2026-12-17`)

| Metric | Observed Value | Threshold / Status |
|---|---|---|
| **Total HTTP Requests** | `3,154` (`65.90 req/s`) over `47.9s` (`1,784` iterations, `37.27 iter/s`) | **Passed** |
| **Functional Checks (`GET /api/turfs 200`, `GET /api/slots/available 200`, `POST /api/bookings no 5xx`)** | **`100.00%` (`3,148 / 3,148`)** | **Passed** |
| **Unexpected / 5xx Errors (`unexpected_errors`)** | **`0.00%` (`0 / 1,784`)** *(Note: k6 built-in `http_req_failed` shows `12.52%` / `395 out of 3,154` due to intentional expected HTTP `409 Conflict` & `400 max-bookings` rejections during concurrent slot contention — zero 5xx occurred)* | **Passed** |
| **Overall HTTP Duration (`http_req_duration`)** | `avg = 53.44 ms`, `med = 26.50 ms`, **`p(95) = 175.91 ms`**, `max = 1.85 s` (`expected_response:true`: `avg = 50.87 ms`, `p(95) = 163.35 ms`) | **Passed** (`<600 ms`) |
| **Browse Discovery Latency (`browse_latency_ms`)** | `avg = 43.95 ms`, `med = 23.00 ms`, **`p(95) = 138.61 ms`**, `max = 1.043 s` | **Passed** (`<400 ms`) |
| **Booking Contention Latency (`booking_latency_ms`)** | `avg = 109.90 ms`, `med = 47.69 ms`, **`p(95) = 367.26 ms`**, `max = 1.857 s` | **Passed** (`<800 ms`) |

---

## 3. JVM, HikariCP & PostgreSQL Resource Usage

Measured on local baseline 47s 33-VU k6 run (`PID 1132`) prior to `V4` migration:

| Component | Metric | Observed Measurement |
|---|---|---|
| **JVM Process (PID 1132)** | Resident Set Size (RSS) | `722.2 MB` before -> `708.9 MB` after load |
| **JVM Actuator (`jvm.memory.used?tag=area:heap`)** | Heap Used (post-load) | `105.3 MB` |
| **JVM Process CPU** | Cumulative CPU time | `66.22s` before -> `138.47s` after (`+72.25s` across 47s load) |
| **HikariCP Pool (`hikaricp.connections.*`)** | Max / Post-Load Active | `max = 12.0`, `active = 0.0` (zero leaked connections) |
| **PostgreSQL 17 (`pg_stat_database` on `turf_dev_db`)** | `xact_commit` | `1,838` -> `6,136` (`+4,298` committed transactions) |
| **PostgreSQL 17 (`pg_stat_database` on `turf_dev_db`)** | Buffer cache vs Disk reads | `blks_hit: 137,204 -> 194,328` (`+57,124` buffer hits), `blks_read: 44 -> 44` (`0` new disk reads during run) |

---

## 4. Database Query Plans & Optimizations Applied

- **Migrations Applied (`V3__performance_indexes.sql` + `V4__audit_indexes_and_cleanup.sql`):**
  - Partial active-verified turf index (`idx_turfs_active_verified`, `idx_turf_listings_city_active_verified`), booking overlap index (`excl_bookings_no_overlap` GiST), pending expiration partial index (`idx_bookings_pending_expiry`), unsettled booking index (`idx_bookings_settlement_pending`), refresh token index (`idx_refresh_tokens_user_active`), and 15 additional composite/filter indexes (`dynamic_pricing_rules`, `reviews`, `refunds`, `wallet_transactions`, `team_members`, `revoked_access_tokens`).
  - Eliminated N+1 queries with `@EntityGraph` / `JOIN FETCH` across `BookingRepository`, `TurfListingRepository`, `TeamRepository`, `TournamentRepository`, `ReviewRepository`, `UserService` (`findByUserIdIn`), and DB-side aggregation in `AuditLogRepository`.
- **PostgreSQL `EXPLAIN ANALYZE` Observed Execution Times:**
  - Booking overlap range scan (`WHERE turf_id = ... AND booking_date = ... AND booking_status NOT IN ('CANCELLED', 'EXPIRED')`): used **`Index Scan using excl_bookings_no_overlap on bookings`**, execution time **`3.202 ms`**.
  - Active Solapur turf lookup (`WHERE city = 'Solapur' AND is_active = true`): execution time **`0.292 ms`**.
- **Flutter Caching & Connection Efficiency:**
  - `CacheInterceptor` caches read-only discovery endpoints (`/turfs`, `/turfs/search`, `/tournaments`) while bypassing mutable slot/booking endpoints.
  - `CachedNetworkImage` avoids redundant image downloads.
