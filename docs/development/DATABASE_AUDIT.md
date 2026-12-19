# PostgreSQL Database Audit (Phase 00 Baseline)

**Engine:** Local PostgreSQL `17.6` (`localhost:5432`)

## 1. Database Inventory
- `turf_booking_db`: Preserved historical production-shaped DB (`users=5, turf_owners=2, turf_listings=2, bookings=27`). Passes all 8 checks in `database/staging_integrity_checks.sql` (`0` anomalies, `0` overlapping active bookings). Note: does NOT yet contain `flyway_schema_history`; verified cleanly via isolated `turf_audit_hist_db` restore + Flyway baseline `V1 -> V2 -> V3` (`3.628s`, Hibernate `validate` passed).
- `turf_dev_db`: Active local development DB (`Flyway v1..v3` applied cleanly).
- `turf_test_db`: Isolated integration test DB (`@ActiveProfiles("pgtest")`, `Flyway v1..v3` applied cleanly).

## 2. Critical Database Bugs & Query Defects
1. **`RefundRepository.findWithFilters` Nullable Filter Crash (`BUG-001`):** `(:status IS NULL OR r.status = :status) AND (:startDate IS NULL OR r.requestedAt >= :startDate)` causes PostgreSQL JDBC parameter type inference HTTP `500` when `null`.
2. **Legacy SQL Drift (`database/schema.sql`, `database/performance_indexes.sql`):** Completely incompatible with `V1`–`V3` and JPA entity column/PK names.
3. **Missing Flyway Indexes (Requires `V4` migration):**
   - `turf_listings(city, is_active, is_verified)`
   - `dynamic_pricing_rules(turf_id, is_active)`
   - `reviews(turf_id, created_at DESC)`
   - `wallet_transactions(wallet_id, created_at DESC)`
   - `refunds(user_id, requested_at DESC)` & `refunds(status, requested_at DESC)`
   - `bookings(booking_date, booking_status, payment_status)` & `bookings(user_id, booking_date, booking_status)`
   - `team_members(user_id)` & `teams(captain_id, is_active)`
   - `revoked_access_tokens(expires_at)` & `refresh_tokens(expires_at)`
4. **N+1 & Unbounded Loads:** Present in `UserService.getAllUsers`, `BookingRepository` paginated listings, `SettlementService`, `TurfService.getFilteredTurfs` (post-pagination Java subscription filter + unclamped `acos`), `AdminService.getAllTurfs` (`findAll()`), `SecurityAuditService.checkForSuspiciousActivities` (1-min full-hour scan).
5. **`open-in-view=false` Serialization Crashes:** `TeamService.getMyTeams`, `ReviewService.getTurfReviews`, `TournamentController.getMatches`, `PricingRuleController`, `OwnerSlotController.toggleSlotBlock`.
6. **Minor `V1` Dead Columns:** `users.wallet_balance`, `transactions.error`, `wallet_transactions.reference_id`.
