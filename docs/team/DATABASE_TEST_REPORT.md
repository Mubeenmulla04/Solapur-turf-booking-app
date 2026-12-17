# PostgreSQL Database & Data Integrity Test Report

**Engine Audited:** PostgreSQL `17.6` (local host `localhost:5432`)  
**Databases Verified:** `turf_booking_db` (historical preserved), `turf_dev_db` (`dev`), `turf_test_db` (`pgtest`), and temporary restored `turf_audit_hist_db` (dropped cleanly after drill).

---

## 1. Historical Database Verification (`turf_booking_db`)

- **Row Counts Verified Untouched:** `users = 5`, `turf_owners = 2`, `turf_listings = 2`, `bookings = 27` (`22 CONFIRMED / CASH_ON_BOOKING`, `2 CANCELLED / PARTIAL_ONLINE_CASH`, `2 CANCELLED / CASH_ON_BOOKING`, `1 CANCELLED / FULL_ONLINE`).
- **`database/staging_integrity_checks.sql` Result:** **`0` anomalies** across all 8 queries (`0` negative wallet balances, `0` overlapping active bookings, `0` duplicate payment transactions, `0` duplicate wallet ledger refs, `0` orphan refunds/settlements/bookings).
- **Isolated Historical Flyway Migration Drill (`turf_audit_hist_db`):**
  1. Took custom dump of `turf_booking_db` (`pg_dump -F c`) and restored into `turf_audit_hist_db`.
  2. Booted backend JAR (`FLYWAY_ENABLED=true`, `spring.flyway.baseline-on-migrate=true`, `DDL_AUTO=validate`).
  3. **Observed Flyway Output (`hist_flyway.log`):**
     - `Successfully baselined schema with version: 1`
     - `Successfully applied 2 migrations to schema "public", now at version v3 (execution time 00:03.628s)`
     - `Initialized JPA EntityManagerFactory for persistence unit 'default'` (Hibernate `validate` **PASSED** cleanly on real historical data!).
  - **Gap Found:** `turf_booking_db` itself does not yet contain `flyway_schema_history` (`relation "flyway_schema_history" does not exist`) until a formal local cutover is run.

---

## 2. Concurrency, Constraints & Performance Test Results

- **GiST Overlap Constraint (`excl_bookings_no_overlap`):** Verified by `BookingConcurrencyAndPaymentPgTest` — `100` simultaneous booking attempts for one slot yielded exact **`1` created / `99` conflict-rejected**, and partial time overlaps (`09:00-11:00`, `11:00-13:00`, `10:30-11:30` against `10:00-12:00`) were rejected cleanly.
- **Query Plans Observed (`k6` & `EXPLAIN ANALYZE` on `turf_dev_db`):**
  - Booking overlap scan used **`Index Scan using excl_bookings_no_overlap on bookings`** (`Execution Time: 3.202 ms`).
  - Active turf query (`WHERE city = 'Solapur' AND is_active = true`) executed in `0.292 ms` (`Seq Scan` on small seeded dataset; composite index `(city, is_active, is_verified)` absent from `V3`).

---

## 3. Schema Drift, N+1 & Query Bugs Found

1. **Obsolete SQL Drift (`database/schema.sql`, `database/performance_indexes.sql`):** Completely incompatible with Flyway `V1`–`V3` and JPA entities (different PK names `user_id`/`booking_id` vs `id`, missing columns/tables). Executing `performance_indexes.sql` against live DB fails on nonexistent columns.
2. **Nullable Parameter PostgreSQL Bug (`RefundRepository.findWithFilters`):** `(:status IS NULL OR r.status = :status) AND (:startDate IS NULL OR ...)` fails at runtime on PostgreSQL when optional filter params are `null` (`GET /api/refunds/admin/all` returned **HTTP `500`** live).
3. **Missing Flyway Indexes (`V4` Needed):** `turf_listings(city, is_active, is_verified)`, `dynamic_pricing_rules(turf_id, is_active)`, `reviews(turf_id, created_at DESC)`, `wallet_transactions(wallet_id, created_at DESC)`, `refunds(user_id, requested_at DESC)`, `bookings(booking_date, booking_status, payment_status)`, `revoked_access_tokens(expires_at)`.
4. **N+1 & Unbounded Loads:** Multiple services (`UserService.getAllUsers`, `BookingRepository` listing without user/owner joins, `SettlementService`, `TurfService.getFilteredTurfs` post-pagination filter, `AdminService.getAllTurfs`, `SecurityAuditService` 1-min scan) trigger N+1 selects or unbounded loads.
5. **Minor Dead DB Columns (`V1`):** `users.wallet_balance`, `transactions.error`, `wallet_transactions.reference_id`.
