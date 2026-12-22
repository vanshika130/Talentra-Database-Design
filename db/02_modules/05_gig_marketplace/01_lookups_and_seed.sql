-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/05_gig_marketplace/01_lookups_and_seed.sql
-- Module: Gig Marketplace (Individual Module - Phase 2/3)
-- Purpose: Enumeration lookup tables & baseline seed data for gig requests,
--          pricing, one-way applications, external fulfilment, favourite/
--          blacklist entries, and availability.
-- Standards: Section 2 (Gig rules), Section 5 (Rule Groups 1, 2, 3, 4, 7)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_gig_pricing_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(30)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_gig_pricing_type_code UNIQUE (code)
);

CREATE TABLE lookup_gig_request_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(30)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_gig_request_status_code UNIQUE (code)
);

CREATE TABLE lookup_gig_application_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(30)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_gig_app_status_code UNIQUE (code)
);

CREATE TABLE lookup_gig_fulfilment_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_gig_fulfilment_status_code UNIQUE (code)
);

CREATE TABLE lookup_gig_list_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(30)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_gig_list_type_code UNIQUE (code)
);

CREATE TABLE lookup_availability_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_availability_status_code UNIQUE (code)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_gig_pricing_type (code, name_label_key, sort_order) VALUES
    ('fixed', 'gig_pricing.fixed', 1),
    ('hourly', 'gig_pricing.hourly', 2),
    ('daily', 'gig_pricing.daily', 3),
    ('milestone', 'gig_pricing.milestone', 4);

INSERT INTO lookup_gig_request_status (code, name_label_key, sort_order) VALUES
    ('draft', 'gig_request_status.draft', 1),
    ('open', 'gig_request_status.open', 2),
    ('paused', 'gig_request_status.paused', 3),
    ('assigned', 'gig_request_status.assigned', 4),
    ('completed', 'gig_request_status.completed', 5),
    ('cancelled', 'gig_request_status.cancelled', 6),
    ('expired', 'gig_request_status.expired', 7);

INSERT INTO lookup_gig_application_status (code, name_label_key, sort_order) VALUES
    ('applied', 'gig_app_status.applied', 1),
    ('under_review', 'gig_app_status.under_review', 2),
    ('accepted', 'gig_app_status.accepted', 3),
    ('rejected', 'gig_app_status.rejected', 4),
    ('withdrawn', 'gig_app_status.withdrawn', 5);

INSERT INTO lookup_gig_fulfilment_status (code, name_label_key, sort_order) VALUES
    ('pending_handoff', 'gig_fulfilment.pending_handoff', 1),
    ('handed_off', 'gig_fulfilment.handed_off', 2),
    ('in_progress', 'gig_fulfilment.in_progress', 3),
    ('completed', 'gig_fulfilment.completed', 4),
    ('disputed', 'gig_fulfilment.disputed', 5),
    ('cancelled', 'gig_fulfilment.cancelled', 6),
    ('reconciled', 'gig_fulfilment.reconciled', 7);

INSERT INTO lookup_gig_list_type (code, name_label_key, sort_order) VALUES
    ('favourite', 'gig_list.favourite', 1),
    ('blacklist', 'gig_list.blacklist', 2);

INSERT INTO lookup_availability_status (code, name_label_key, sort_order) VALUES
    ('available', 'availability.available', 1),
    ('partially_available', 'availability.partially_available', 2),
    ('unavailable', 'availability.unavailable', 3);
