-- ==============================================================================
-- V2: Booking Overlap Protection, Reservation Expiry, Auth Token Revocation,
--     Payment Reconciliation, Refund Idempotency, and Settlement Integrity
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;

-- 1. Clean up audit_logs legacy nullable columns (replaces startup ALTER TABLE)
ALTER TABLE audit_logs ALTER COLUMN user_id DROP NOT NULL;
ALTER TABLE audit_logs ALTER COLUMN success DROP NOT NULL;
ALTER TABLE audit_logs DROP COLUMN IF EXISTS created_at;
ALTER TABLE audit_logs DROP COLUMN IF EXISTS updated_at;

-- 2. OTP attempt tracking
ALTER TABLE otp_codes ADD COLUMN IF NOT EXISTS attempts INTEGER NOT NULL DEFAULT 0;

-- 3. Bookings: reservation expiry, idempotency, settlement link, and GiST exclusion
ALTER TABLE bookings ADD COLUMN IF NOT EXISTS reserved_until TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE bookings ADD COLUMN IF NOT EXISTS expired_at TIMESTAMP(6) WITHOUT TIME ZONE;
ALTER TABLE bookings ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(128);
ALTER TABLE bookings ADD COLUMN IF NOT EXISTS settlement_id UUID REFERENCES settlements(id);

ALTER TABLE bookings DROP CONSTRAINT IF EXISTS unique_slot;
ALTER TABLE bookings DROP CONSTRAINT IF EXISTS excl_bookings_no_overlap;
ALTER TABLE bookings ADD CONSTRAINT excl_bookings_no_overlap
    EXCLUDE USING gist (
        turf_id WITH =,
        booking_date WITH =,
        tsrange((booking_date + start_time), (booking_date + end_time), '[)') WITH &&
    )
    WHERE (booking_status NOT IN ('CANCELLED', 'EXPIRED'));

CREATE UNIQUE INDEX IF NOT EXISTS uk_bookings_user_idempotency
    ON bookings(user_id, idempotency_key)
    WHERE idempotency_key IS NOT NULL;

-- 4. Persistent refresh token rotation & access token revocation
CREATE TABLE IF NOT EXISTS refresh_tokens (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_id VARCHAR(64) NOT NULL UNIQUE,
    token_hash VARCHAR(128) NOT NULL UNIQUE,
    expires_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    revoked BOOLEAN NOT NULL DEFAULT FALSE,
    revoked_at TIMESTAMP(6) WITHOUT TIME ZONE,
    replaced_by_token_id VARCHAR(64)
);

CREATE TABLE IF NOT EXISTS revoked_access_tokens (
    token_id VARCHAR(64) PRIMARY KEY,
    expires_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL
);

-- 5. Transaction type check expansion (include OWNER_SUBSCRIPTION)
ALTER TABLE transactions DROP CONSTRAINT IF EXISTS transactions_transaction_type_check;
ALTER TABLE transactions ADD CONSTRAINT transactions_transaction_type_check
    CHECK (transaction_type IN ('BOOKING_PAYMENT', 'WALLET_TOPUP', 'REFUND', 'TOURNAMENT_FEE', 'OWNER_SUBSCRIPTION'));

-- 6. Webhook event idempotency log
CREATE TABLE IF NOT EXISTS webhook_events (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    event_id VARCHAR(128) UNIQUE,
    event_type VARCHAR(64) NOT NULL,
    gateway_order_id VARCHAR(255),
    gateway_payment_id VARCHAR(255),
    payload TEXT,
    status VARCHAR(32) NOT NULL,
    error_message TEXT,
    processed_at TIMESTAMP(6) WITHOUT TIME ZONE
);

-- 7. Payment exceptions & reconciliation records
CREATE TABLE IF NOT EXISTS payment_exceptions (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    booking_id UUID REFERENCES bookings(id),
    transaction_id UUID REFERENCES transactions(id),
    gateway_order_id VARCHAR(255),
    gateway_payment_id VARCHAR(255),
    amount NUMERIC(10, 2) NOT NULL,
    exception_type VARCHAR(64) NOT NULL,
    status VARCHAR(32) NOT NULL,
    resolution_notes TEXT,
    resolved_by VARCHAR(255),
    resolved_at TIMESTAMP(6) WITHOUT TIME ZONE
);

-- 8. Refund gateway tracking & idempotency
ALTER TABLE refunds ADD COLUMN IF NOT EXISTS gateway_refund_id VARCHAR(255);
ALTER TABLE refunds ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(128);
ALTER TABLE refunds ADD COLUMN IF NOT EXISTS refund_type VARCHAR(32);
ALTER TABLE refunds ADD COLUMN IF NOT EXISTS gateway_status VARCHAR(32);

CREATE UNIQUE INDEX IF NOT EXISTS uk_refunds_gateway_refund_id
    ON refunds(gateway_refund_id)
    WHERE gateway_refund_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uk_refunds_idempotency_key
    ON refunds(idempotency_key)
    WHERE idempotency_key IS NOT NULL;

-- 9. Wallet ledger uniqueness & integrity constraints
CREATE UNIQUE INDEX IF NOT EXISTS uk_wallet_tx_ref
    ON wallet_transactions(wallet_id, transaction_reference)
    WHERE transaction_reference IS NOT NULL;

ALTER TABLE user_wallets DROP CONSTRAINT IF EXISTS chk_user_wallets_non_negative;
ALTER TABLE user_wallets ADD CONSTRAINT chk_user_wallets_non_negative
    CHECK (balance >= 0);

-- 10. Settlements: deductions, payout mode, and immutable per-booking join table
ALTER TABLE settlements ADD COLUMN IF NOT EXISTS total_refunds NUMERIC(10, 2) NOT NULL DEFAULT 0;
ALTER TABLE settlements ADD COLUMN IF NOT EXISTS gateway_fee NUMERIC(10, 2) NOT NULL DEFAULT 0;
ALTER TABLE settlements ADD COLUMN IF NOT EXISTS payout_mode VARCHAR(32) NOT NULL DEFAULT 'SIMULATED_DEV';

CREATE TABLE IF NOT EXISTS settlement_items (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    settlement_id UUID NOT NULL REFERENCES settlements(id) ON DELETE CASCADE,
    booking_id UUID NOT NULL UNIQUE REFERENCES bookings(id),
    gross_amount NUMERIC(10, 2) NOT NULL,
    refunded_amount NUMERIC(10, 2) NOT NULL DEFAULT 0,
    commission_amount NUMERIC(10, 2) NOT NULL DEFAULT 0,
    gateway_fee NUMERIC(10, 2) NOT NULL DEFAULT 0,
    net_amount NUMERIC(10, 2) NOT NULL
);
