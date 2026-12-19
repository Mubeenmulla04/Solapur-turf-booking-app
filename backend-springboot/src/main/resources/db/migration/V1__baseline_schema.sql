-- ==============================================================================
-- V1: Baseline PostgreSQL Schema (Aligned 1:1 with JPA Entities & Live DB)
-- ==============================================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    email VARCHAR(255) NOT NULL UNIQUE,
    full_name VARCHAR(255) NOT NULL,
    is_active BOOLEAN NOT NULL,
    is_verified BOOLEAN NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    phone VARCHAR(255) NOT NULL UNIQUE,
    role VARCHAR(255) NOT NULL CHECK (role IN ('USER', 'OWNER', 'ADMIN')),
    favorite_sports VARCHAR(255),
    loyalty_points INTEGER,
    preferred_time_slots VARCHAR(255),
    wallet_balance DOUBLE PRECISION,
    fcm_token VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS turf_owners (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    address_line1 VARCHAR(255) NOT NULL,
    address_line2 VARCHAR(255),
    bank_account_number VARCHAR(255),
    business_name VARCHAR(255) NOT NULL,
    city VARCHAR(255) NOT NULL,
    contact_number VARCHAR(255) NOT NULL,
    ifsc_code VARCHAR(255),
    is_active BOOLEAN NOT NULL,
    pending_settlement NUMERIC(12, 2) NOT NULL,
    pin_code VARCHAR(255) NOT NULL,
    state VARCHAR(255) NOT NULL,
    total_earnings NUMERIC(12, 2) NOT NULL,
    upi_id VARCHAR(255) NOT NULL,
    verification_documents JSONB,
    verification_status VARCHAR(255) NOT NULL CHECK (verification_status IN ('PENDING', 'APPROVED', 'REJECTED')),
    user_id UUID NOT NULL UNIQUE REFERENCES users(id),
    gst_number VARCHAR(255),
    pan_number VARCHAR(255),
    subscription_expires_at TIMESTAMP(6) WITHOUT TIME ZONE,
    trial_ends_at TIMESTAMP(6) WITHOUT TIME ZONE,
    trial_starts_at TIMESTAMP(6) WITHOUT TIME ZONE,
    subscription_status VARCHAR(255) NOT NULL DEFAULT 'TRIAL'
);

CREATE TABLE IF NOT EXISTS turf_listings (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    address VARCHAR(255) NOT NULL,
    amenities JSONB,
    city VARCHAR(255) NOT NULL,
    description VARCHAR(2000),
    hourly_rate NUMERIC(10, 2) NOT NULL,
    is_active BOOLEAN NOT NULL,
    is_indoor BOOLEAN,
    is_verified BOOLEAN NOT NULL,
    latitude NUMERIC(10, 8),
    longitude NUMERIC(11, 8),
    name VARCHAR(255) NOT NULL,
    peak_hour_rate NUMERIC(10, 2),
    peak_hours JSONB,
    pin_code VARCHAR(255) NOT NULL,
    pitch_size VARCHAR(255),
    rating_average NUMERIC(3, 2),
    review_count INTEGER,
    rules TEXT,
    sport_type VARCHAR(255) NOT NULL CHECK (sport_type IN ('BOX_CRICKET', 'FOOTBALL', 'TENNIS', 'BASKETBALL', 'VOLLEYBALL', 'BADMINTON', 'MULTI_SPORT')),
    state VARCHAR(255) NOT NULL,
    surface_type VARCHAR(255) NOT NULL CHECK (surface_type IN ('ARTIFICIAL_GRASS', 'NATURAL_GRASS', 'CONCRETE', 'WOODEN', 'SYNTHETIC_HARD_COURT', 'CLAY')),
    owner_id UUID NOT NULL REFERENCES turf_owners(id),
    image_urls JSONB,
    closing_time TIME(6) WITHOUT TIME ZONE,
    opening_time TIME(6) WITHOUT TIME ZONE,
    is_featured BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS turf_images (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    display_order INTEGER,
    image_url VARCHAR(255) NOT NULL,
    is_primary BOOLEAN NOT NULL,
    turf_id UUID NOT NULL REFERENCES turf_listings(id)
);

CREATE TABLE IF NOT EXISTS turf_operating_hours (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    close_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    day_of_week VARCHAR(10) NOT NULL,
    is_closed BOOLEAN NOT NULL,
    open_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    turf_id UUID NOT NULL REFERENCES turf_listings(id),
    UNIQUE (turf_id, day_of_week)
);

CREATE TABLE IF NOT EXISTS dynamic_pricing_rules (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    day_of_week INTEGER,
    description VARCHAR(255),
    end_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    is_active BOOLEAN NOT NULL,
    multiplier NUMERIC(4, 2) NOT NULL,
    start_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    turf_id UUID NOT NULL REFERENCES turf_listings(id)
);

CREATE TABLE IF NOT EXISTS availability_slots (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    date DATE NOT NULL,
    end_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    start_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    status VARCHAR(255) NOT NULL CHECK (status IN ('AVAILABLE', 'BOOKED', 'BLOCKED', 'MAINTENANCE')),
    turf_id UUID NOT NULL REFERENCES turf_listings(id),
    price NUMERIC(10, 2),
    UNIQUE (turf_id, date, start_time)
);

CREATE TABLE IF NOT EXISTS coupons (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    code VARCHAR(255) NOT NULL UNIQUE,
    discount_type VARCHAR(255) NOT NULL CHECK (discount_type IN ('PERCENTAGE', 'FIXED')),
    discount_value NUMERIC(10, 2) NOT NULL,
    is_active BOOLEAN NOT NULL,
    max_discount NUMERIC(10, 2),
    min_amount NUMERIC(10, 2) NOT NULL,
    times_used INTEGER NOT NULL,
    usage_limit INTEGER,
    valid_from TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    valid_until TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL
);

CREATE TABLE IF NOT EXISTS bookings (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    advance_amount NUMERIC(10, 2) NOT NULL,
    base_amount NUMERIC(10, 2) NOT NULL,
    booking_date DATE NOT NULL,
    booking_status VARCHAR(255) NOT NULL,
    cancellation_reason VARCHAR(255),
    cash_amount NUMERIC(10, 2) NOT NULL,
    discount_amount NUMERIC(10, 2) NOT NULL,
    duration_hours NUMERIC(4, 2) NOT NULL,
    end_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    final_amount NUMERIC(10, 2) NOT NULL,
    owner_share NUMERIC(10, 2) NOT NULL,
    payment_method VARCHAR(255) NOT NULL,
    payment_status VARCHAR(255) NOT NULL,
    peak_surcharge NUMERIC(10, 2) NOT NULL,
    platform_commission NUMERIC(10, 2) NOT NULL,
    start_time TIME(6) WITHOUT TIME ZONE NOT NULL,
    coupon_id UUID REFERENCES coupons(id),
    slot_id UUID UNIQUE REFERENCES availability_slots(id),
    turf_id UUID NOT NULL REFERENCES turf_listings(id),
    user_id UUID NOT NULL REFERENCES users(id),
    additional_amount NUMERIC(10, 2),
    cancellation_time TIMESTAMP(6) WITHOUT TIME ZONE,
    old_date_time TIMESTAMP(6) WITHOUT TIME ZONE,
    refund_amount NUMERIC(10, 2),
    refund_method VARCHAR(255),
    reschedule_notes TEXT,
    reschedule_reason VARCHAR(255),
    rescheduled_at TIMESTAMP(6) WITHOUT TIME ZONE
);

CREATE TABLE IF NOT EXISTS transactions (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    amount NUMERIC(10, 2) NOT NULL,
    error TEXT,
    gateway_order_id VARCHAR(255) NOT NULL UNIQUE,
    gateway_payment_id VARCHAR(255) UNIQUE,
    gateway_signature VARCHAR(255),
    status VARCHAR(255) NOT NULL CHECK (status IN ('PENDING', 'SUCCESS', 'FAILED', 'REFUNDED')),
    transaction_type VARCHAR(255) NOT NULL CHECK (transaction_type IN ('BOOKING_PAYMENT', 'WALLET_TOPUP', 'REFUND', 'TOURNAMENT_FEE')),
    booking_id UUID REFERENCES bookings(id),
    user_id UUID NOT NULL REFERENCES users(id),
    failure_reason TEXT
);

CREATE TABLE IF NOT EXISTS refunds (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    approved_amount NUMERIC(10, 2),
    notes TEXT,
    original_amount NUMERIC(10, 2) NOT NULL,
    processed_at TIMESTAMP(6) WITHOUT TIME ZONE,
    processed_by VARCHAR(255),
    reason TEXT,
    refund_method VARCHAR(255),
    rejection_reason text,
    requested_amount NUMERIC(10, 2) NOT NULL,
    requested_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    status VARCHAR(255) NOT NULL CHECK (status IN ('REQUESTED', 'PENDING', 'APPROVED', 'PROCESSED', 'REJECTED', 'CANCELLED', 'FAILED')),
    transaction_id VARCHAR(255),
    booking_id UUID NOT NULL REFERENCES bookings(id),
    user_id UUID NOT NULL REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS settlements (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    bank_reference VARCHAR(255),
    commission_amount NUMERIC(10, 2) NOT NULL,
    period_end DATE NOT NULL,
    period_start DATE NOT NULL,
    processed_at TIMESTAMP(6) WITHOUT TIME ZONE,
    settlement_amount NUMERIC(10, 2) NOT NULL,
    status VARCHAR(255) NOT NULL CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED')),
    transaction_fee NUMERIC(10, 2) NOT NULL,
    owner_id UUID NOT NULL REFERENCES turf_owners(id),
    error_message TEXT,
    generated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    platform_commission NUMERIC(10, 2),
    total_bookings INTEGER,
    total_revenue NUMERIC(10, 2)
);

CREATE TABLE IF NOT EXISTS user_wallets (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    balance NUMERIC(10, 2) NOT NULL,
    is_active BOOLEAN NOT NULL,
    total_added NUMERIC(12, 2) NOT NULL,
    total_spent NUMERIC(12, 2) NOT NULL,
    user_id UUID NOT NULL UNIQUE REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS wallet_transactions (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    amount NUMERIC(10, 2) NOT NULL,
    description VARCHAR(255) NOT NULL,
    reference_id VARCHAR(255),
    transaction_type VARCHAR(255) NOT NULL CHECK (transaction_type IN ('CREDIT', 'DEBIT')),
    wallet_id UUID NOT NULL REFERENCES user_wallets(id),
    transaction_reference VARCHAR(255),
    type VARCHAR(255) NOT NULL
);

CREATE TABLE IF NOT EXISTS reviews (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    comment VARCHAR(1000),
    is_verified BOOLEAN NOT NULL,
    rating INTEGER NOT NULL,
    turf_id UUID NOT NULL REFERENCES turf_listings(id),
    user_id UUID NOT NULL REFERENCES users(id),
    CONSTRAINT unique_user_turf_review UNIQUE (user_id, turf_id)
);

CREATE TABLE IF NOT EXISTS teams (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    city VARCHAR(255) NOT NULL,
    is_active BOOLEAN NOT NULL,
    logo_url VARCHAR(255),
    name VARCHAR(255) NOT NULL UNIQUE,
    sport_type VARCHAR(255) NOT NULL CHECK (sport_type IN ('BOX_CRICKET', 'FOOTBALL', 'TENNIS', 'BASKETBALL', 'VOLLEYBALL', 'BADMINTON', 'MULTI_SPORT')),
    captain_id UUID NOT NULL REFERENCES users(id),
    description VARCHAR(255),
    invite_code VARCHAR(8) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS team_members (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    joined_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    role VARCHAR(255) NOT NULL CHECK (role IN ('CAPTAIN', 'VICE_CAPTAIN', 'MEMBER')),
    team_id UUID NOT NULL REFERENCES teams(id),
    user_id UUID NOT NULL REFERENCES users(id),
    UNIQUE (team_id, user_id)
);

CREATE TABLE IF NOT EXISTS tournaments (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    banner_url VARCHAR(255),
    creator_id UUID NOT NULL,
    creator_type VARCHAR(255) NOT NULL,
    description VARCHAR(2000),
    end_date DATE NOT NULL,
    entry_fee_per_team NUMERIC(10, 2) NOT NULL,
    format VARCHAR(255) NOT NULL CHECK (format IN ('KNOCKOUT', 'LEAGUE', 'GROUP_AND_KNOCKOUT', 'CUSTOM')),
    max_teams INTEGER NOT NULL,
    name VARCHAR(255) NOT NULL,
    prize_pool_runner_up NUMERIC(10, 2),
    prize_pool_winner NUMERIC(10, 2) NOT NULL,
    registration_deadline TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    registration_status VARCHAR(255) NOT NULL CHECK (registration_status IN ('OPEN', 'CLOSED', 'FULL')),
    sport_type VARCHAR(255) NOT NULL CHECK (sport_type IN ('BOX_CRICKET', 'FOOTBALL', 'TENNIS', 'BASKETBALL', 'VOLLEYBALL', 'BADMINTON', 'MULTI_SPORT')),
    start_date DATE NOT NULL,
    tournament_status VARCHAR(255) NOT NULL CHECK (tournament_status IN ('UPCOMING', 'ONGOING', 'COMPLETED', 'CANCELLED')),
    turf_id UUID REFERENCES turf_listings(id)
);

CREATE TABLE IF NOT EXISTS tournament_registrations (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    amount_paid NUMERIC(10, 2) NOT NULL,
    payment_reference VARCHAR(255),
    payment_status VARCHAR(255) NOT NULL,
    registration_date TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    status VARCHAR(255) NOT NULL,
    team_id UUID NOT NULL REFERENCES teams(id),
    tournament_id UUID NOT NULL REFERENCES tournaments(id),
    UNIQUE (tournament_id, team_id)
);

CREATE TABLE IF NOT EXISTS tournament_matches (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    court_number VARCHAR(255),
    match_number INTEGER NOT NULL,
    prev_match_a_id UUID,
    prev_match_b_id UUID,
    round INTEGER NOT NULL,
    scheduled_start_time TIMESTAMP(6) WITHOUT TIME ZONE,
    score_a INTEGER,
    score_b INTEGER,
    status VARCHAR(255) NOT NULL,
    team_a_id UUID REFERENCES teams(id),
    team_b_id UUID REFERENCES teams(id),
    tournament_id UUID NOT NULL REFERENCES tournaments(id),
    winner_id UUID REFERENCES teams(id)
);

CREATE TABLE IF NOT EXISTS notifications (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    is_read BOOLEAN NOT NULL,
    message VARCHAR(1000) NOT NULL,
    title VARCHAR(255) NOT NULL,
    notification_type VARCHAR(255),
    user_id UUID NOT NULL REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS otp_codes (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    code VARCHAR(6) NOT NULL,
    email VARCHAR(255) NOT NULL,
    expiry TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    is_used BOOLEAN NOT NULL
);

CREATE TABLE IF NOT EXISTS platform_settings (
    id UUID PRIMARY KEY,
    created_at TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    updated_at TIMESTAMP(6) WITHOUT TIME ZONE,
    is_maintenance_mode BOOLEAN NOT NULL,
    maximum_advance_booking_days INTEGER NOT NULL,
    minimum_cancellation_hours INTEGER NOT NULL,
    platform_fee_percentage NUMERIC(38, 2) NOT NULL,
    platform_name VARCHAR(255) NOT NULL,
    support_contact VARCHAR(255) NOT NULL,
    support_email VARCHAR(255) NOT NULL,
    max_bookings_per_user INTEGER NOT NULL DEFAULT 5,
    partial_advance_amount NUMERIC(38, 2) NOT NULL
);

CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY,
    action VARCHAR(1000) NOT NULL,
    entity_id UUID,
    entity_type VARCHAR(255),
    error_message VARCHAR(255),
    ip_address VARCHAR(255),
    new_values text,
    old_values text,
    success BOOLEAN,
    "timestamp" TIMESTAMP(6) WITHOUT TIME ZONE NOT NULL,
    user_agent VARCHAR(255),
    user_email VARCHAR(255) NOT NULL,
    user_id UUID,
    user_role VARCHAR(255) NOT NULL,
    actor VARCHAR(255)
);
