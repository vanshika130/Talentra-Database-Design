-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/05_gig_marketplace/02_tables.sql
-- Module: Gig Marketplace (Individual Module - Phase 2/3)
-- Scope: Separate gig worker profiles, service offerings, skills, availability,
--        gig requests, one-way gig applications, non-overlapping gig
--        assignments (B35 EXCLUDE USING gist!), external fulfilment handoff,
--        external earnings snapshots (append-only), favourite/blacklist lists,
--        and completed gig ratings.
-- Standards: Section 2 (Gig rules), Section 5 (Rule Groups 1-7), Section 6
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- Required for EXCLUDE USING gist combining scalar equality (=) with tstzrange overlap (&&)
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ----------------------------------------------------------------------------
-- 1. gig_worker_profile (Distinct from permanent/temp candidate_profile)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_worker_profile (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_profile_id    BIGINT        REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE SET NULL,
    display_name            VARCHAR(150)  NOT NULL,
    headline                VARCHAR(240),
    service_summary         TEXT,
    content_language_id     BIGINT        REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    primary_city_id         BIGINT        REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    default_pricing_type_id BIGINT        REFERENCES lookup_gig_pricing_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    default_charge_rate     NUMERIC(14,2),
    currency_code           CHAR(3),
    is_available            BOOLEAN       NOT NULL DEFAULT TRUE,
    is_verified             BOOLEAN       NOT NULL DEFAULT FALSE,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT uq_gig_worker_profile_user UNIQUE (app_user_id),
    CONSTRAINT chk_gig_worker_rate_pair CHECK (
        (default_charge_rate IS NULL AND currency_code IS NULL) OR
        (default_charge_rate IS NOT NULL AND currency_code IS NOT NULL AND default_charge_rate >= 0 AND currency_code = UPPER(currency_code))
    )
);
CREATE INDEX idx_gig_worker_city_available ON gig_worker_profile (primary_city_id, is_available) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_gig_worker_profile_updated_at
    BEFORE UPDATE ON gig_worker_profile
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE gig_worker_profile IS 'Separate gig worker profile per Section 2 business rules; optional link to candidate_profile.';
COMMENT ON COLUMN gig_worker_profile.default_charge_rate IS '[Sensitive] Fixed-precision decimal rate paired with currency_code.';

-- ----------------------------------------------------------------------------
-- 2. gig_worker_service (Service offerings & optional per-service pricing)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_worker_service (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_worker_profile_id   BIGINT        NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    service_title           VARCHAR(150)  NOT NULL,
    service_description     VARCHAR(1000),
    pricing_type_id         BIGINT        NOT NULL REFERENCES lookup_gig_pricing_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    charge_rate             NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    is_active               BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_gig_service_rate CHECK (charge_rate >= 0 AND currency_code = UPPER(currency_code))
);
CREATE INDEX idx_gig_worker_service_worker_id ON gig_worker_service (gig_worker_profile_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_gig_worker_service_updated_at
    BEFORE UPDATE ON gig_worker_service
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 3. gig_worker_skill (Connects gig worker to Master Data skill taxonomy)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_worker_skill (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_worker_profile_id   BIGINT       NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    skill_id                BIGINT       NOT NULL REFERENCES skill(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    proficiency_level_id    BIGINT       NOT NULL REFERENCES lookup_proficiency_level(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    years_experience        NUMERIC(4,1),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_gig_worker_skill UNIQUE (gig_worker_profile_id, skill_id),
    CONSTRAINT chk_gig_worker_skill_years CHECK (years_experience IS NULL OR (years_experience >= 0 AND years_experience <= 60))
);
CREATE INDEX idx_gig_worker_skill_skill_id ON gig_worker_skill (skill_id);

CREATE TRIGGER trg_gig_worker_skill_updated_at
    BEFORE UPDATE ON gig_worker_skill
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 4. gig_worker_availability (Explicit availability windows)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_worker_availability (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_worker_profile_id   BIGINT       NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    availability_status_id  BIGINT       NOT NULL REFERENCES lookup_availability_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    window_start_at         TIMESTAMPTZ  NOT NULL,
    window_end_at           TIMESTAMPTZ  NOT NULL,
    note_text               VARCHAR(300),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_gig_availability_window CHECK (window_end_at > window_start_at)
);
CREATE INDEX idx_gig_availability_worker_window ON gig_worker_availability (gig_worker_profile_id, window_start_at, window_end_at);

CREATE TRIGGER trg_gig_worker_availability_updated_at
    BEFORE UPDATE ON gig_worker_availability
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. gig_request (Short-duration, project-based with window & defined price)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_request (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT        NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    posted_by_user_id       BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    gig_code                VARCHAR(40)   NOT NULL,
    title_text              VARCHAR(200)  NOT NULL,
    description_text        TEXT          NOT NULL,
    content_language_id     BIGINT        REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    city_id                 BIGINT        REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    work_type_id            BIGINT        NOT NULL REFERENCES work_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    pricing_type_id         BIGINT        NOT NULL REFERENCES lookup_gig_pricing_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    request_status_id       BIGINT        NOT NULL REFERENCES lookup_gig_request_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    price_amount            NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    window_start_at         TIMESTAMPTZ   NOT NULL,
    window_end_at           TIMESTAMPTZ   NOT NULL,
    workers_needed          INTEGER       NOT NULL DEFAULT 1,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT uq_gig_request_org_code UNIQUE (organisation_id, gig_code),
    CONSTRAINT chk_gig_request_price CHECK (price_amount >= 0 AND currency_code = UPPER(currency_code)),
    CONSTRAINT chk_gig_request_window CHECK (window_end_at > window_start_at),
    CONSTRAINT chk_gig_request_workers CHECK (workers_needed >= 1)
);
CREATE INDEX idx_gig_request_org_status ON gig_request (organisation_id, request_status_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_gig_request_window ON gig_request (request_status_id, window_start_at, window_end_at) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_gig_request_updated_at
    BEFORE UPDATE ON gig_request
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 6. gig_application (One-way flow: worker applies; requester accepts/rejects)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_application (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_request_id          BIGINT        NOT NULL REFERENCES gig_request(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    gig_worker_profile_id   BIGINT        NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    application_status_id   BIGINT        NOT NULL REFERENCES lookup_gig_application_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    worker_note             VARCHAR(1000),
    applied_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    decided_by_user_id      BIGINT        REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    decided_at              TIMESTAMPTZ,
    decision_note           VARCHAR(500),
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_gig_application_request_worker UNIQUE (gig_request_id, gig_worker_profile_id),
    CONSTRAINT chk_gig_application_decision_time CHECK (decided_at IS NULL OR decided_at >= applied_at)
);
CREATE INDEX idx_gig_application_worker_id ON gig_application (gig_worker_profile_id, applied_at DESC);
CREATE INDEX idx_gig_application_status_id ON gig_application (gig_request_id, application_status_id);

CREATE TRIGGER trg_gig_application_updated_at
    BEFORE UPDATE ON gig_application
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE gig_application IS 'One-way gig application only (no bidirectional bidding per Section 2).';

-- ----------------------------------------------------------------------------
-- 7. gig_assignment (External fulfilment handoff + NO-OVERLAP constraint B35!)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_assignment (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_request_id          BIGINT       NOT NULL REFERENCES gig_request(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    gig_application_id      BIGINT       NOT NULL REFERENCES gig_application(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    gig_worker_profile_id   BIGINT       NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    fulfilment_status_id    BIGINT       NOT NULL REFERENCES lookup_gig_fulfilment_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assigned_start_at       TIMESTAMPTZ  NOT NULL,
    assigned_end_at         TIMESTAMPTZ  NOT NULL,
    external_handoff_ref    VARCHAR(150),
    idempotency_key         VARCHAR(100) NOT NULL,
    reconciled_at           TIMESTAMPTZ,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_gig_assignment_application UNIQUE (gig_application_id),
    CONSTRAINT uq_gig_assignment_handoff_ref UNIQUE (external_handoff_ref),
    CONSTRAINT uq_gig_assignment_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_gig_assignment_window CHECK (assigned_end_at > assigned_start_at),
    -- Backlog B35: database-enforced rule preventing overlapping gig windows for the same worker
    CONSTRAINT excl_gig_assignment_no_overlap EXCLUDE USING gist (
        gig_worker_profile_id WITH =,
        tstzrange(assigned_start_at, assigned_end_at, '[)') WITH &&
    ) WHERE (is_active = TRUE)
);
CREATE INDEX idx_gig_assignment_request_id ON gig_assignment (gig_request_id);
CREATE INDEX idx_gig_assignment_fulfilment_status ON gig_assignment (fulfilment_status_id);

CREATE TRIGGER trg_gig_assignment_updated_at
    BEFORE UPDATE ON gig_assignment
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE gig_assignment IS 'Accepted gig handoff to external fulfilment system; enforces non-overlapping active windows per worker via EXCLUDE USING gist.';

-- ----------------------------------------------------------------------------
-- 8. gig_earnings_snapshot (Section 6 External Boundary - append-only!)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_earnings_snapshot (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_assignment_id       BIGINT        NOT NULL REFERENCES gig_assignment(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    source_system_code      VARCHAR(60)   NOT NULL,
    external_sync_ref       VARCHAR(150)  NOT NULL,
    estimated_amount        NUMERIC(14,2),
    total_amount            NUMERIC(14,2),
    projected_amount        NUMERIC(14,2),
    currency_code           CHAR(3)       NOT NULL,
    reconciled_at           TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_gig_earnings_sync_ref UNIQUE (source_system_code, external_sync_ref),
    CONSTRAINT chk_gig_earnings_amounts CHECK (
        currency_code = UPPER(currency_code) AND
        (estimated_amount IS NULL OR estimated_amount >= 0) AND
        (total_amount IS NULL OR total_amount >= 0) AND
        (projected_amount IS NULL OR projected_amount >= 0)
    )
);
CREATE INDEX idx_gig_earnings_assignment_time ON gig_earnings_snapshot (gig_assignment_id, reconciled_at DESC);

CREATE TRIGGER trg_gig_earnings_snapshot_append_only
    BEFORE UPDATE OR DELETE ON gig_earnings_snapshot
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE gig_earnings_snapshot IS 'Append-only reconciled earnings sourced from external gig fulfilment system (Section 2 & 6 boundary).';

-- ----------------------------------------------------------------------------
-- 9. gig_worker_list_entry (Requester favourite & blacklist lists)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_worker_list_entry (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE CASCADE,
    gig_worker_profile_id   BIGINT       NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    list_type_id            BIGINT       NOT NULL REFERENCES lookup_gig_list_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    added_by_user_id        BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    reason_text             VARCHAR(500),
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_gig_worker_list_entry UNIQUE (organisation_id, gig_worker_profile_id, list_type_id)
);
CREATE INDEX idx_gig_worker_list_worker_id ON gig_worker_list_entry (gig_worker_profile_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_gig_worker_list_entry_updated_at
    BEFORE UPDATE ON gig_worker_list_entry
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 10. gig_rating (Requester ratings for completed gigs)
-- ----------------------------------------------------------------------------
CREATE TABLE gig_rating (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    gig_assignment_id       BIGINT       NOT NULL REFERENCES gig_assignment(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    rated_by_user_id        BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    rating_score            NUMERIC(3,2) NOT NULL,
    review_text             VARCHAR(1000),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_gig_rating_assignment_rater UNIQUE (gig_assignment_id, rated_by_user_id),
    CONSTRAINT chk_gig_rating_score CHECK (rating_score >= 1.00 AND rating_score <= 5.00)
);
CREATE INDEX idx_gig_rating_assignment_id ON gig_rating (gig_assignment_id);

CREATE TRIGGER trg_gig_rating_updated_at
    BEFORE UPDATE ON gig_rating
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
