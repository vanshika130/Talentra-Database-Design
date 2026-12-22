-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/06_licences_devices_sessions/01_lookups_and_seed.sql
-- Module: Licences, Seats, Devices and Sessions (Individual Module - Phase 3)
-- Purpose: Enumeration lookup tables & baseline seed data for licences,
--          seats, devices, sessions, login outcomes, and revocations.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7, 9) - Zero free-text enums.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_licence_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_licence_status_code UNIQUE (code)
);

CREATE TABLE lookup_seat_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_seat_status_code UNIQUE (code)
);

CREATE TABLE lookup_device_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_device_type_code UNIQUE (code)
);

CREATE TABLE lookup_session_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_session_status_code UNIQUE (code)
);

CREATE TABLE lookup_login_outcome (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_login_outcome_code UNIQUE (code)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_licence_status (code, name_label_key, sort_order) VALUES
    ('active', 'licence_status.active', 1),
    ('suspended', 'licence_status.suspended', 2),
    ('expired', 'licence_status.expired', 3),
    ('cancelled', 'licence_status.cancelled', 4);

INSERT INTO lookup_seat_status (code, name_label_key, sort_order) VALUES
    ('assigned', 'seat_status.assigned', 1),
    ('released', 'seat_status.released', 2),
    ('revoked', 'seat_status.revoked', 3);

INSERT INTO lookup_device_type (code, name_label_key, sort_order) VALUES
    ('desktop_web', 'device_type.desktop_web', 1),
    ('mobile_web', 'device_type.mobile_web', 2),
    ('android_app', 'device_type.android_app', 3),
    ('ios_app', 'device_type.ios_app', 4),
    ('tablet', 'device_type.tablet', 5);

INSERT INTO lookup_session_status (code, name_label_key, sort_order) VALUES
    ('active', 'session_status.active', 1),
    ('expired', 'session_status.expired', 2),
    ('logged_out', 'session_status.logged_out', 3),
    ('revoked', 'session_status.revoked', 4);

INSERT INTO lookup_login_outcome (code, name_label_key, sort_order) VALUES
    ('success', 'login_outcome.success', 1),
    ('invalid_credentials', 'login_outcome.invalid_credentials', 2),
    ('account_locked', 'login_outcome.account_locked', 3),
    ('mfa_failed', 'login_outcome.mfa_failed', 4),
    ('device_limit_exceeded', 'login_outcome.device_limit_exceeded', 5),
    ('seat_unavailable', 'login_outcome.seat_unavailable', 6);
