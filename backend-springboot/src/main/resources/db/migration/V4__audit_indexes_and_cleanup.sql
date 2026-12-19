-- V4: Verified Missing Performance Indexes & OTP Hash Schema Preparation
-- Safe for existing and fresh databases (idempotent DDL only).

-- 1. Support hashed OTP storage + verification attempt tracking
ALTER TABLE otp_codes ALTER COLUMN code TYPE VARCHAR(128);
ALTER TABLE otp_codes ADD COLUMN IF NOT EXISTS attempts INTEGER NOT NULL DEFAULT 0;

-- 2. Turf catalog & owner lookup indexes
CREATE INDEX IF NOT EXISTS idx_turfs_city_active_verified
    ON turf_listings (LOWER(city), is_active, is_verified)
    WHERE is_active = true AND is_verified = true;

CREATE INDEX IF NOT EXISTS idx_turf_owners_verification_sub
    ON turf_owners (verification_status, subscription_status);

CREATE INDEX IF NOT EXISTS idx_turf_images_turf_order
    ON turf_images (turf_id, display_order);

CREATE INDEX IF NOT EXISTS idx_dynamic_pricing_turf_active
    ON dynamic_pricing_rules (turf_id, is_active);

CREATE INDEX IF NOT EXISTS idx_reviews_turf_created
    ON reviews (turf_id, created_at DESC);

-- 3. Refunds, wallet ledger, transactions & token cleanup indexes
CREATE INDEX IF NOT EXISTS idx_refunds_user_requested
    ON refunds (user_id, requested_at DESC);

CREATE INDEX IF NOT EXISTS idx_refunds_status_requested
    ON refunds (status, requested_at DESC);

CREATE INDEX IF NOT EXISTS idx_wallet_tx_wallet_created
    ON wallet_transactions (wallet_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_transactions_user_created
    ON transactions (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_revoked_tokens_expires
    ON revoked_access_tokens (expires_at);

-- 4. Notifications, teams & tournaments indexes
CREATE INDEX IF NOT EXISTS idx_notifications_user_created
    ON notifications (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_team_members_user
    ON team_members (user_id);

CREATE INDEX IF NOT EXISTS idx_teams_captain_active
    ON teams (captain_id, is_active);

CREATE INDEX IF NOT EXISTS idx_tournament_matches_lookup
    ON tournament_matches (tournament_id, round, match_number);

CREATE INDEX IF NOT EXISTS idx_tournaments_status
    ON tournaments (tournament_status, registration_status);
