-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/07_sourcing_and_consultants/01_lookups_and_seed.sql
-- Module: Sourcing and Consultant Requests (Individual Module - Phase 3)
-- Purpose: Enumeration lookup tables & baseline seed data for consultant
--          sourcing requests, bulk outreach batches, and recipient statuses.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7) - Zero free-text enums.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_sourcing_request_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_sourcing_req_status_code UNIQUE (code)
);

CREATE TABLE lookup_outreach_batch_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_outreach_batch_status_code UNIQUE (code)
);

CREATE TABLE lookup_outreach_recipient_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_outreach_recip_status_code UNIQUE (code)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_sourcing_request_status (code, name_label_key, sort_order) VALUES
    ('pending', 'sourcing_status.pending', 1),
    ('accepted', 'sourcing_status.accepted', 2),
    ('declined', 'sourcing_status.declined', 3),
    ('withdrawn', 'sourcing_status.withdrawn', 4),
    ('expired', 'sourcing_status.expired', 5),
    ('closed', 'sourcing_status.closed', 6);

INSERT INTO lookup_outreach_batch_status (code, name_label_key, sort_order) VALUES
    ('draft', 'outreach_batch.draft', 1),
    ('queued', 'outreach_batch.queued', 2),
    ('sending', 'outreach_batch.sending', 3),
    ('completed', 'outreach_batch.completed', 4),
    ('failed', 'outreach_batch.failed', 5),
    ('cancelled', 'outreach_batch.cancelled', 6);

INSERT INTO lookup_outreach_recipient_status (code, name_label_key, sort_order) VALUES
    ('pending', 'outreach_recip.pending', 1),
    ('sent', 'outreach_recip.sent', 2),
    ('delivered', 'outreach_recip.delivered', 3),
    ('opened', 'outreach_recip.opened', 4),
    ('replied', 'outreach_recip.replied', 5),
    ('bounced', 'outreach_recip.bounced', 6),
    ('opted_out', 'outreach_recip.opted_out', 7),
    ('blocked', 'outreach_recip.blocked', 8),
    ('failed', 'outreach_recip.failed', 9);
