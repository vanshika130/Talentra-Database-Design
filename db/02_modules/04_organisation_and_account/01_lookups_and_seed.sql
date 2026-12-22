-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/04_organisation_and_account/01_lookups_and_seed.sql
-- Module: Organisation and Account (Individual Module - Phase 2)
-- Purpose: Enumeration lookup tables & baseline seed data for accounts,
--          organisations, tax identifiers, verification, and account admins.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7) - Zero free-text enums.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_account_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_account_status_code UNIQUE (code)
);

CREATE TABLE lookup_organisation_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_organisation_type_code UNIQUE (code)
);

CREATE TABLE lookup_org_verification_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_org_verification_status_code UNIQUE (code)
);

CREATE TABLE lookup_tax_identifier_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_tax_identifier_type_code UNIQUE (code)
);

CREATE TABLE lookup_account_admin_role (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_account_admin_role_code UNIQUE (code)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_account_status (code, name_label_key, sort_order) VALUES
    ('pending', 'account_status.pending', 1),
    ('active', 'account_status.active', 2),
    ('suspended', 'account_status.suspended', 3),
    ('closed', 'account_status.closed', 4);

INSERT INTO lookup_organisation_type (code, name_label_key, sort_order) VALUES
    ('employer', 'org_type.employer', 1),
    ('client', 'org_type.client', 2),
    ('staffing_agency', 'org_type.staffing_agency', 3),
    ('campus_institution', 'org_type.campus_institution', 4),
    ('gig_requester', 'org_type.gig_requester', 5);

INSERT INTO lookup_org_verification_status (code, name_label_key, sort_order) VALUES
    ('unverified', 'org_verify.unverified', 1),
    ('pending', 'org_verify.pending', 2),
    ('verified', 'org_verify.verified', 3),
    ('rejected', 'org_verify.rejected', 4),
    ('expired', 'org_verify.expired', 5);

INSERT INTO lookup_tax_identifier_type (code, name_label_key, sort_order) VALUES
    ('gstin', 'tax_id.gstin', 1),
    ('pan', 'tax_id.pan', 2),
    ('cin', 'tax_id.cin', 3),
    ('ein', 'tax_id.ein', 4),
    ('vat', 'tax_id.vat', 5),
    ('utr', 'tax_id.utr', 6),
    ('company_reg_no', 'tax_id.company_reg_no', 7);

INSERT INTO lookup_account_admin_role (code, name_label_key, sort_order) VALUES
    ('primary_owner', 'account_admin.primary_owner', 1),
    ('billing_admin', 'account_admin.billing_admin', 2),
    ('user_admin', 'account_admin.user_admin', 3);
