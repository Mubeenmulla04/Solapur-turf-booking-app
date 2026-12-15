-- ==============================================================================
-- V3: Composite & Partial Performance Indexes
-- ==============================================================================

CREATE INDEX IF NOT EXISTS idx_turfs_active_verified
    ON turf_listings(is_active, is_verified)
    WHERE is_active = TRUE AND is_verified = TRUE;

CREATE INDEX IF NOT EXISTS idx_turfs_sport_type
    ON turf_listings(sport_type);

CREATE INDEX IF NOT EXISTS idx_turfs_owner_id
    ON turf_listings(owner_id);

CREATE INDEX IF NOT EXISTS idx_bookings_turf_date_status
    ON bookings(turf_id, booking_date, booking_status);

CREATE INDEX IF NOT EXISTS idx_bookings_user_created
    ON bookings(user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_bookings_pending_expiry
    ON bookings(booking_status, reserved_until)
    WHERE booking_status = 'PENDING' AND reserved_until IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_bookings_settlement_pending
    ON bookings(turf_id, booking_status, payment_status, settlement_id)
    WHERE settlement_id IS NULL;

CREATE INDEX IF NOT EXISTS idx_otp_email_expiry
    ON otp_codes(email, expiry);

CREATE INDEX IF NOT EXISTS idx_settlements_owner_status
    ON settlements(owner_id, status);

CREATE INDEX IF NOT EXISTS idx_settlement_items_settlement
    ON settlement_items(settlement_id);

CREATE INDEX IF NOT EXISTS idx_transactions_booking_status_type
    ON transactions(booking_id, status, transaction_type);

CREATE INDEX IF NOT EXISTS idx_refunds_booking_status
    ON refunds(booking_id, status);

CREATE INDEX IF NOT EXISTS idx_payment_exceptions_status_created
    ON payment_exceptions(status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_active
    ON refresh_tokens(user_id, revoked, expires_at);

CREATE INDEX IF NOT EXISTS idx_users_role
    ON users(role);

CREATE INDEX IF NOT EXISTS idx_audit_logs_timestamp
    ON audit_logs("timestamp" DESC);
