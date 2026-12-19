-- ==============================================================================
-- V6: Passwordless OTP Login/Signup & Google Sign-In Support
-- Safe additive migration preserving all existing users and OTP records.
-- ==============================================================================

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS auth_provider VARCHAR(32) NOT NULL DEFAULT 'LOCAL',
    ADD COLUMN IF NOT EXISTS google_sub VARCHAR(255),
    ADD COLUMN IF NOT EXISTS avatar_url VARCHAR(512);

CREATE UNIQUE INDEX IF NOT EXISTS uk_users_google_sub
    ON users(google_sub)
    WHERE google_sub IS NOT NULL;

ALTER TABLE otp_codes
    ALTER COLUMN code TYPE VARCHAR(128);

ALTER TABLE otp_codes
    ADD COLUMN IF NOT EXISTS purpose VARCHAR(32) NOT NULL DEFAULT 'PASSWORD_RESET',
    ADD COLUMN IF NOT EXISTS target_channel VARCHAR(16) NOT NULL DEFAULT 'EMAIL';

CREATE INDEX IF NOT EXISTS idx_otp_email_purpose
    ON otp_codes(email, purpose, is_used, created_at DESC);
