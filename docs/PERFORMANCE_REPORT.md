# Performance Benchmark Report — Solapur Turf Booking App

> **Important Scope Disclaimer:** All load measurements below were executed locally using `k6` (`tests/load/solapur-turf-load.js`) directly against `http://127.0.0.1:8080` (`dev` profile, local Windows PostgreSQL 17, `RATE_LIMIT_GENERAL_PER_MINUTE=20000` so loopback VUs were not throttled by per-IP rate limiting). **Per project rules, Cloudflare Quick Tunnel was NOT load-tested, and local loopback numbers must not be cited directly as multi-region production capacity guarantees.**

---

## 1. Benchmark Profile & Target Workload

- **Business Target:** ~1,000 bookings/day peak simulation plus high read-heavy turf/slot discovery traffic (~25:8 browse-to-booking VU ratio).
- **Script:** [`tests/load/solapur-turf-load.js`](../tests/load/solapur-turf-load.js)
  - `browse_discovery`: Ramping up to **25 concurrent VUs** over 45s calling `GET /api/turfs` and `GET /api/slots/available`.
  - `booking_peak`: **8 concurrent VUs** for 35s contending on overlapping `(turfId, bookingDate, slot)` windows via `POST /api/bookings` (`FULL_ONLINE`, max 33 total concurrent VUs).
- **Thresholds Defined:** `http_req_duration p95 < 600ms`, `browse_latency_ms p95 < 400ms`, `booking_latency_ms p95 < 800ms`, `unexpected_errors rate < 1%`.

---

## 2. Observed `k6` Results (`dev` Profile -> `127.0.0.1:8080`)

| Metric | Observed Value | Threshold / Status |
|---|---|---|
| **Total HTTP Requests** | `3,769` (`80.12 req/s`) over `47.0s` (`2,129` iterations) | **Passed** |
| **Functional Checks (`GET /api/turfs 200`, `GET /api/slots/available 200`, `POST /api/bookings no 5xx`)** | **`100.00%` (`3,763 / 3,763`)** | **Passed** |
| **Unexpected / 5xx Errors (`unexpected_errors`)** | **`0.00%` (`0 / 2,129`)** *(Note: k6 built-in `http_req_failed` shows `12.47%` / `470` due to intentional expected HTTP `409 Conflict` & `400 max-bookings` rejections during concurrent slot contention — zero 5xx occurred)* | **Passed** |
| **Overall HTTP Duration (`http_req_duration`)** | `avg = 20.74 ms`, `med = 9.20 ms`, **`p(95) = 55.52 ms`**, `max = 1.47 s` | **Passed** (`<600 ms`) |
| **Browse Discovery Latency (`browse_latency_ms`)** | `avg = 15.08 ms`, `med = 7.93 ms`, **`p(95) = 41.56 ms`**, `max = 641.20 ms` | **Passed** (`<400 ms`) |
| **Booking Contention Latency (`booking_latency_ms`)** | `avg = 54.65 ms`, `med = 19.25 ms`, **`p(95) = 204.31 ms`**, `max = 1.472 s` | **Passed** (`<800 ms`) |

---

## 3. JVM, HikariCP & PostgreSQL Resource Usage

Measured immediately before and after the 47s 33-VU k6 run (`PID 1132`):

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

- **Migrations Applied (`V3__performance_indexes.sql`):**
  - Partial active-verified turf index (`idx_turfs_active_verified`), booking overlap index (`excl_bookings_no_overlap` GiST), pending expiration partial index (`idx_bookings_pending_expiry`), unsettled booking index (`idx_bookings_settlement_pending`), refresh token index (`idx_refresh_tokens_user_active`), and financial lookup indexes.
- **PostgreSQL `EXPLAIN ANALYZE` Observed Execution Times:**
  - Booking overlap range scan (`WHERE turf_id = ... AND booking_date = ... AND booking_status NOT IN ('CANCELLED', 'EXPIRED')`): used **`Index Scan using excl_bookings_no_overlap on bookings`**, execution time **`3.202 ms`**.
  - Active Solapur turf lookup (`WHERE city = 'Solapur' AND is_active = true`): execution time **`0.292 ms`**.
- **Flutter Caching & Connection Efficiency:**
  - `CacheInterceptor` caches read-only discovery endpoints (`/turfs`, `/turfs/search`, `/tournaments`) while bypassing mutable slot/booking endpoints.
  - `CachedNetworkImage` avoids redundant image downloads.
