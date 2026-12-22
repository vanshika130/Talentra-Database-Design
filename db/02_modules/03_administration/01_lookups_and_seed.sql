-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/03_administration/01_lookups_and_seed.sql
-- Module: Administration (Individual Module - Phase 2 / Shared Team Items)
-- Purpose: Enumeration lookup tables & baseline seed data for RBAC,
--          credentials, consent, identity verification, blocking, audit,
--          and system error logging.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7) - Zero free-text enums.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_user_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_user_status_code UNIQUE (code)
);

CREATE TABLE lookup_credential_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_credential_type_code UNIQUE (code)
);

CREATE TABLE lookup_consent_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(50)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_consent_type_code UNIQUE (code)
);

CREATE TABLE lookup_identity_verification_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_id_verification_status_code UNIQUE (code)
);

CREATE TABLE lookup_block_target_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_block_target_type_code UNIQUE (code)
);

CREATE TABLE lookup_audit_action (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(50)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_audit_action_code UNIQUE (code)
);

CREATE TABLE lookup_error_severity (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(30)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    severity_rank   SMALLINT     NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_error_severity_code UNIQUE (code),
    CONSTRAINT chk_lookup_error_severity_rank CHECK (severity_rank BETWEEN 1 AND 10)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_user_status (code, name_label_key, sort_order) VALUES
    ('pending_verification', 'user_status.pending_verification', 1),
    ('active', 'user_status.active', 2),
    ('suspended', 'user_status.suspended', 3),
    ('locked', 'user_status.locked', 4),
    ('deactivated', 'user_status.deactivated', 5);

INSERT INTO lookup_credential_type (code, name_label_key, sort_order) VALUES
    ('password', 'credential_type.password', 1),
    ('oauth_sso', 'credential_type.oauth_sso', 2),
    ('api_key', 'credential_type.api_key', 3),
    ('passkey', 'credential_type.passkey', 4);

INSERT INTO lookup_consent_type (code, name_label_key, sort_order) VALUES
    ('terms_of_service', 'consent.terms_of_service', 1),
    ('privacy_policy', 'consent.privacy_policy', 2),
    ('data_processing', 'consent.data_processing', 3),
    ('marketing_email', 'consent.marketing_email', 4),
    ('job_alerts', 'consent.job_alerts', 5),
    ('profile_visibility', 'consent.profile_visibility', 6);

INSERT INTO lookup_identity_verification_status (code, name_label_key, sort_order) VALUES
    ('pending', 'id_verify.pending', 1),
    ('verified', 'id_verify.verified', 2),
    ('failed', 'id_verify.failed', 3),
    ('expired', 'id_verify.expired', 4),
    ('revoked', 'id_verify.revoked', 5);

INSERT INTO lookup_block_target_type (code, name_label_key, sort_order) VALUES
    ('user', 'block_target.user', 1),
    ('organisation', 'block_target.organisation', 2),
    ('candidate_profile', 'block_target.candidate_profile', 3);

INSERT INTO lookup_audit_action (code, name_label_key, sort_order) VALUES
    ('create', 'audit.create', 1),
    ('update', 'audit.update', 2),
    ('delete', 'audit.delete', 3),
    ('login_success', 'audit.login_success', 4),
    ('login_failed', 'audit.login_failed', 5),
    ('logout', 'audit.logout', 6),
    ('role_assigned', 'audit.role_assigned', 7),
    ('role_revoked', 'audit.role_revoked', 8),
    ('block_created', 'audit.block_created', 9),
    ('block_removed', 'audit.block_removed', 10),
    ('consent_granted', 'audit.consent_granted', 11),
    ('consent_revoked', 'audit.consent_revoked', 12),
    ('session_revoked', 'audit.session_revoked', 13),
    ('device_limit_exceeded', 'audit.device_limit_exceeded', 14),
    ('sensitive_read', 'audit.sensitive_read', 15),
    ('export_download', 'audit.export_download', 16);

INSERT INTO lookup_error_severity (code, name_label_key, severity_rank, sort_order) VALUES
    ('debug', 'error_severity.debug', 1, 1),
    ('info', 'error_severity.info', 2, 2),
    ('warning', 'error_severity.warning', 3, 3),
    ('error', 'error_severity.error', 4, 4),
    ('critical', 'error_severity.critical', 5, 5);
