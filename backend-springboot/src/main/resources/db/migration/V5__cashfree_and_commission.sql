-- ==============================================================================
-- V5: Cashfree Payments, Easy Split Marketplace & Configurable 3% Commission
-- Safe additive migration preserving historical Razorpay, booking & settlement rows.
-- ==============================================================================

-- 1. Set default platform commission baseline from 10% -> 3%
UPDATE platform_settings
   SET platform_fee_percentage = 3.00
 WHERE platform_fee_percentage = 10.00;

ALTER TABLE platform_settings
    ALTER COLUMN platform_fee_percentage SET DEFAULT 3.00;

-- 2. Extend existing payment/booking/webhook/refund tables non-destructively
ALTER TABLE bookings
    ADD COLUMN IF NOT EXISTS payment_provider VARCHAR(32) NOT NULL DEFAULT 'RAZORPAY';

ALTER TABLE transactions
    ADD COLUMN IF NOT EXISTS provider VARCHAR(32) NOT NULL DEFAULT 'RAZORPAY',
    ADD COLUMN IF NOT EXISTS payment_session_id VARCHAR(255),
    ADD COLUMN IF NOT EXISTS payment_method_channel VARCHAR(64),
    ADD COLUMN IF NOT EXISTS provider_reference VARCHAR(255);

ALTER TABLE webhook_events
    ADD COLUMN IF NOT EXISTS provider VARCHAR(32) NOT NULL DEFAULT 'RAZORPAY',
    ADD COLUMN IF NOT EXISTS event_timestamp VARCHAR(64),
    ADD COLUMN IF NOT EXISTS received_at TIMESTAMP(6) WITHOUT TIME ZONE;

UPDATE webhook_events
   SET received_at = created_at
 WHERE received_at IS NULL;

ALTER TABLE refunds
    ADD COLUMN IF NOT EXISTS provider VARCHAR(32) NOT NULL DEFAULT 'RAZORPAY',
    ADD COLUMN IF NOT EXISTS split_reversal_status VARCHAR(32),
    ADD COLUMN IF NOT EXISTS split_adjustment_reference VARCHAR(255);

-- 3. Global & owner-level commission configurations (versioned for historical audit)
CREATE TABLE IF NOT EXISTS commission_settings (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    global_commission_percentage NUMERIC(5, 2) NOT NULL
        CHECK (global_commission_percentage >= 0 AND global_commission_percentage <= 50),
    effective_from TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by VARCHAR(255),
    notes VARCHAR(500)
);

INSERT INTO commission_settings (
    id, created_at, updated_at, global_commission_percentage, effective_from, is_active, created_by, notes
)
SELECT
    '00000000-0000-0000-0000-000000000003'::uuid,
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP,
    3.00,
    CURRENT_TIMESTAMP,
    TRUE,
    'SYSTEM',
    'Initial platform commission rate (3%)'
WHERE NOT EXISTS (SELECT 1 FROM commission_settings);

CREATE TABLE IF NOT EXISTS owner_commission_settings (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    owner_id UUID NOT NULL REFERENCES turf_owners(id) ON DELETE CASCADE,
    commission_percentage NUMERIC(5, 2) NOT NULL
        CHECK (commission_percentage >= 0 AND commission_percentage <= 50),
    effective_from TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by VARCHAR(255),
    notes VARCHAR(500)
);

-- 4. Immutable per-booking commission snapshot
CREATE TABLE IF NOT EXISTS commission_records (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    booking_id UUID NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE CASCADE,
    owner_id UUID NOT NULL REFERENCES turf_owners(id),
    commission_setting_id UUID REFERENCES commission_settings(id),
    owner_commission_setting_id UUID REFERENCES owner_commission_settings(id),
    commission_percentage NUMERIC(5, 2) NOT NULL CHECK (commission_percentage >= 0 AND commission_percentage <= 50),
    commission_amount NUMERIC(10, 2) NOT NULL CHECK (commission_amount >= 0),
    owner_amount NUMERIC(10, 2) NOT NULL CHECK (owner_amount >= 0),
    total_amount NUMERIC(10, 2) NOT NULL CHECK (total_amount >= 0),
    currency VARCHAR(10) NOT NULL DEFAULT 'INR',
    calculated_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL
);

-- 5. Cashfree Easy Split vendor accounts (linked 1:1 with turf_owners)
CREATE TABLE IF NOT EXISTS vendor_accounts (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    turf_owner_id UUID NOT NULL UNIQUE REFERENCES turf_owners(id) ON DELETE CASCADE,
    provider VARCHAR(32) NOT NULL DEFAULT 'CASHFREE',
    provider_vendor_id VARCHAR(128) NOT NULL UNIQUE,
    onboarding_status VARCHAR(32) NOT NULL DEFAULT 'NOT_STARTED',
    kyc_status VARCHAR(32) NOT NULL DEFAULT 'NOT_SUBMITTED',
    settlement_eligibility VARCHAR(32) NOT NULL DEFAULT 'NOT_ELIGIBLE',
    bank_verified BOOLEAN NOT NULL DEFAULT FALSE,
    settlement_status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    schedule_option INTEGER NOT NULL DEFAULT 1,
    rejection_reason TEXT
);

-- 6. Dedicated payment orders & payment transactions (multi-provider)
CREATE TABLE IF NOT EXISTS payment_orders (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    booking_id UUID REFERENCES bookings(id) ON DELETE SET NULL,
    user_id UUID NOT NULL REFERENCES users(id),
    transaction_type VARCHAR(64) NOT NULL,
    provider VARCHAR(32) NOT NULL,
    provider_order_id VARCHAR(255) NOT NULL UNIQUE,
    payment_session_id VARCHAR(255),
    amount NUMERIC(10, 2) NOT NULL CHECK (amount > 0),
    currency VARCHAR(10) NOT NULL DEFAULT 'INR',
    payment_status VARCHAR(32) NOT NULL,
    commission_record_id UUID REFERENCES commission_records(id),
    idempotency_key VARCHAR(128)
);

CREATE UNIQUE INDEX IF NOT EXISTS uk_payment_orders_idempotency
    ON payment_orders(user_id, idempotency_key)
    WHERE idempotency_key IS NOT NULL;

CREATE TABLE IF NOT EXISTS payment_transactions (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    payment_order_id UUID NOT NULL REFERENCES payment_orders(id) ON DELETE CASCADE,
    provider_payment_id VARCHAR(255) NOT NULL UNIQUE,
    payment_method VARCHAR(64),
    upi_app VARCHAR(64),
    transaction_amount NUMERIC(10, 2) NOT NULL CHECK (transaction_amount >= 0),
    transaction_status VARCHAR(32) NOT NULL,
    bank_reference VARCHAR(255),
    failure_reason TEXT,
    payment_time TIMESTAMP(6) WITHOUT TIME ZONE
);

-- 7. Easy Split allocations & provider settlement records
CREATE TABLE IF NOT EXISTS payment_splits (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    booking_id UUID NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
    payment_order_id UUID REFERENCES payment_orders(id) ON DELETE SET NULL,
    provider_order_id VARCHAR(255) NOT NULL,
    vendor_id UUID NOT NULL REFERENCES vendor_accounts(id),
    owner_amount NUMERIC(10, 2) NOT NULL CHECK (owner_amount >= 0),
    platform_amount NUMERIC(10, 2) NOT NULL CHECK (platform_amount >= 0),
    split_status VARCHAR(32) NOT NULL,
    provider_reference VARCHAR(255),
    error_message TEXT
);

CREATE UNIQUE INDEX IF NOT EXISTS uk_payment_splits_order_vendor
    ON payment_splits(provider_order_id, vendor_id);

CREATE TABLE IF NOT EXISTS settlement_records (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    vendor_id UUID NOT NULL REFERENCES vendor_accounts(id),
    provider_settlement_id VARCHAR(255) NOT NULL UNIQUE,
    settlement_amount NUMERIC(10, 2) NOT NULL CHECK (settlement_amount >= 0),
    settlement_status VARCHAR(32) NOT NULL,
    settlement_date TIMESTAMP(6) WITHOUT TIME ZONE,
    utr VARCHAR(255),
    period_start DATE,
    period_end DATE
);

-- 8. Performance indexes
CREATE INDEX IF NOT EXISTS idx_commission_settings_active
    ON commission_settings (is_active, effective_from DESC);

CREATE INDEX IF NOT EXISTS idx_owner_commission_settings_lookup
    ON owner_commission_settings (owner_id, is_active, effective_from DESC);

CREATE INDEX IF NOT EXISTS idx_commission_records_owner_calc
    ON commission_records (owner_id, calculated_at DESC);

CREATE INDEX IF NOT EXISTS idx_vendor_accounts_status
    ON vendor_accounts (onboarding_status, kyc_status, settlement_eligibility);

CREATE INDEX IF NOT EXISTS idx_payment_orders_booking_status
    ON payment_orders (booking_id, payment_status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_payment_orders_user_created
    ON payment_orders (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_payment_transactions_order
    ON payment_transactions (payment_order_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_payment_splits_vendor_status
    ON payment_splits (vendor_id, split_status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_settlement_records_vendor_status
    ON settlement_records (vendor_id, settlement_status, settlement_date DESC);

CREATE INDEX IF NOT EXISTS idx_transactions_provider
    ON transactions (provider, created_at DESC);
