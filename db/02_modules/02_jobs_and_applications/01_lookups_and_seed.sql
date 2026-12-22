-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/02_jobs_and_applications/01_lookups_and_seed.sql
-- Module: Jobs and Applications (Common Module - Phase 1)
-- Purpose: Enumeration lookup tables & baseline seed data for Jobs/Applications.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7) - Zero free-text enums.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- Enumeration Lookup Tables
-- ----------------------------------------------------------------------------
CREATE TABLE lookup_job_category (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_job_category_code UNIQUE (code)
);

CREATE TABLE lookup_job_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_job_status_code UNIQUE (code)
);

CREATE TABLE lookup_publish_state (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_publish_state_code UNIQUE (code)
);

CREATE TABLE lookup_question_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_question_type_code UNIQUE (code)
);

CREATE TABLE lookup_application_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    stage_order     SMALLINT     NOT NULL,
    is_terminal     BOOLEAN      NOT NULL DEFAULT FALSE,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_application_status_code UNIQUE (code),
    CONSTRAINT chk_lookup_application_stage_order CHECK (stage_order >= 1)
);

CREATE TABLE lookup_interview_mode (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_interview_mode_code UNIQUE (code)
);

CREATE TABLE lookup_interview_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_interview_status_code UNIQUE (code)
);

CREATE TABLE lookup_offer_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_offer_status_code UNIQUE (code)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data (All 8 Docket Job Categories + Pipeline Enumerations)
-- ----------------------------------------------------------------------------
INSERT INTO lookup_job_category (code, name_label_key, sort_order) VALUES
    ('gig_project', 'job_category.gig_project', 1),
    ('general_staffing', 'job_category.general_staffing', 2),
    ('professional_staffing', 'job_category.professional_staffing', 3),
    ('permanent_full_time', 'job_category.permanent_full_time', 4),
    ('apprentice', 'job_category.apprentice', 5),
    ('campus_fresher', 'job_category.campus_fresher', 6),
    ('consultant_marketplace', 'job_category.consultant_marketplace', 7),
    ('managed_remote', 'job_category.managed_remote', 8);

INSERT INTO lookup_job_status (code, name_label_key, sort_order) VALUES
    ('draft', 'job_status.draft', 1),
    ('pending_approval', 'job_status.pending_approval', 2),
    ('open', 'job_status.open', 3),
    ('paused', 'job_status.paused', 4),
    ('filled', 'job_status.filled', 5),
    ('closed', 'job_status.closed', 6),
    ('cancelled', 'job_status.cancelled', 7);

INSERT INTO lookup_publish_state (code, name_label_key, sort_order) VALUES
    ('unpublished', 'publish_state.unpublished', 1),
    ('published', 'publish_state.published', 2),
    ('expired', 'publish_state.expired', 3),
    ('archived', 'publish_state.archived', 4);

INSERT INTO lookup_question_type (code, name_label_key, sort_order) VALUES
    ('text', 'question_type.text', 1),
    ('single_choice', 'question_type.single_choice', 2),
    ('multi_choice', 'question_type.multi_choice', 3),
    ('yes_no', 'question_type.yes_no', 4),
    ('numeric', 'question_type.numeric', 5);

INSERT INTO lookup_application_status (code, name_label_key, stage_order, is_terminal, sort_order) VALUES
    ('applied', 'app_status.applied', 1, FALSE, 1),
    ('under_review', 'app_status.under_review', 2, FALSE, 2),
    ('shortlisted', 'app_status.shortlisted', 3, FALSE, 3),
    ('interviewed', 'app_status.interviewed', 4, FALSE, 4),
    ('offered', 'app_status.offered', 5, FALSE, 5),
    ('joined', 'app_status.joined', 6, TRUE, 6),
    ('rejected', 'app_status.rejected', 7, TRUE, 7),
    ('withdrawn', 'app_status.withdrawn', 8, TRUE, 8);

INSERT INTO lookup_interview_mode (code, name_label_key, sort_order) VALUES
    ('in_person', 'interview_mode.in_person', 1),
    ('video', 'interview_mode.video', 2),
    ('phone', 'interview_mode.phone', 3),
    ('panel', 'interview_mode.panel', 4),
    ('assignment', 'interview_mode.assignment', 5);

INSERT INTO lookup_interview_status (code, name_label_key, sort_order) VALUES
    ('scheduled', 'interview_status.scheduled', 1),
    ('completed', 'interview_status.completed', 2),
    ('cancelled', 'interview_status.cancelled', 3),
    ('no_show', 'interview_status.no_show', 4),
    ('rescheduled', 'interview_status.rescheduled', 5);

INSERT INTO lookup_offer_status (code, name_label_key, sort_order) VALUES
    ('draft', 'offer_status.draft', 1),
    ('extended', 'offer_status.extended', 2),
    ('accepted', 'offer_status.accepted', 3),
    ('declined', 'offer_status.declined', 4),
    ('expired', 'offer_status.expired', 5),
    ('revoked', 'offer_status.revoked', 6);
