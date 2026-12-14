-- Candidate indexes only. Review existing indexes and EXPLAIN plans first.
-- Run outside a transaction, on staging before production.
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_booking_user_date_candidate ON bookings(user_id, booking_date DESC);
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_booking_turf_date_candidate ON bookings(turf_id, booking_date) WHERE booking_status <> 'CANCELLED';
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_tx_booking_type_status_candidate ON transactions(booking_id, transaction_type, status);
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_refund_booking_status_candidate ON refunds(booking_id, status);
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_wallet_reference_candidate ON wallet_transactions(wallet_id, transaction_reference);
-- Do not add uniqueness until duplicate checks and historical reconciliation pass.
