-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/04_organisation_and_account/02_tables.sql
-- Module: Organisation and Account (Phase 2) + Cross-Module FK Integration
-- Scope: Account profiles, account administrators, upgraded organisation
--        hierarchy, locations, tax & registration IDs (Section 6 boundary),
--        effective-dated recruiter mapping (B34), and append-only verification
--        event history.
-- Standards: Section 3 (Recruiter rule), Section 5 (Rule Groups 1-7), Section 6
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. account (Top-level commercial/billing account container - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE account (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_code            VARCHAR(40)  NOT NULL,
    account_name            VARCHAR(200) NOT NULL,
    account_status_id       BIGINT       NOT NULL REFERENCES lookup_account_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    primary_country_id      BIGINT       REFERENCES country(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    billing_email           VARCHAR(254) NOT NULL,
    external_account_ref    VARCHAR(100),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT uq_account_code UNIQUE (account_code),
    CONSTRAINT uq_account_external_ref UNIQUE (external_account_ref),
    CONSTRAINT chk_account_billing_email_lower CHECK (billing_email = LOWER(billing_email))
);
CREATE INDEX idx_account_status_id ON account (account_status_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_account_updated_at
    BEFORE UPDATE ON account
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN account.billing_email IS '[Personal] Stored lowercase (max 254 chars).';

-- ----------------------------------------------------------------------------
-- 2. Upgrade organisation anchor stub with full hierarchy & profile fields
-- ----------------------------------------------------------------------------
ALTER TABLE organisation
    ADD COLUMN account_id             BIGINT REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN parent_organisation_id BIGINT REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN organisation_type_id   BIGINT REFERENCES lookup_organisation_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN industry_id            BIGINT REFERENCES industry(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN verification_status_id BIGINT REFERENCES lookup_org_verification_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN website_url            VARCHAR(300),
    ADD COLUMN employee_count_min     INTEGER,
    ADD COLUMN employee_count_max     INTEGER,
    ADD COLUMN founded_year           SMALLINT,
    ADD COLUMN description_text       TEXT,
    ADD COLUMN content_language_id    BIGINT REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD CONSTRAINT chk_org_not_self_parent CHECK (parent_organisation_id IS NULL OR parent_organisation_id <> id),
    ADD CONSTRAINT chk_org_employee_range CHECK (
        (employee_count_min IS NULL OR employee_count_min >= 0) AND
        (employee_count_max IS NULL OR employee_count_max >= 0) AND
        (employee_count_min IS NULL OR employee_count_max IS NULL OR employee_count_min <= employee_count_max)
    ),
    ADD CONSTRAINT chk_org_founded_year CHECK (founded_year IS NULL OR founded_year BETWEEN 1800 AND 2100);

CREATE INDEX idx_organisation_account_id ON organisation (account_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_organisation_parent_id ON organisation (parent_organisation_id) WHERE parent_organisation_id IS NOT NULL AND deleted_at IS NULL;
CREATE INDEX idx_organisation_verification_status ON organisation (verification_status_id) WHERE deleted_at IS NULL;

-- ----------------------------------------------------------------------------
-- 3. account_administrator (Account admins per commercial account)
-- ----------------------------------------------------------------------------
CREATE TABLE account_administrator (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id              BIGINT       NOT NULL REFERENCES account(id) ON UPDATE CASCADE ON DELETE CASCADE,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    account_admin_role_id   BIGINT       NOT NULL REFERENCES lookup_account_admin_role(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    is_primary              BOOLEAN      NOT NULL DEFAULT FALSE,
    assigned_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    revoked_at              TIMESTAMPTZ,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_account_admin_user UNIQUE (account_id, app_user_id),
    CONSTRAINT chk_account_admin_dates CHECK (revoked_at IS NULL OR revoked_at >= assigned_at)
);
CREATE INDEX idx_account_admin_user_id ON account_administrator (app_user_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_account_administrator_updated_at
    BEFORE UPDATE ON account_administrator
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 4. organisation_location (Branches / offices with optional coordinates)
-- ----------------------------------------------------------------------------
CREATE TABLE organisation_location (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE CASCADE,
    location_label          VARCHAR(120) NOT NULL,
    country_id              BIGINT       NOT NULL REFERENCES country(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    state_id                BIGINT       REFERENCES state(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    city_id                 BIGINT       REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    address_line_1          VARCHAR(200),
    address_line_2          VARCHAR(200),
    postal_code             VARCHAR(20),
    latitude                NUMERIC(9,6),
    longitude               NUMERIC(9,6),
    coord_source            VARCHAR(50),
    is_headquarters         BOOLEAN      NOT NULL DEFAULT FALSE,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT chk_org_location_lat CHECK (latitude IS NULL OR (latitude >= -90 AND latitude <= 90)),
    CONSTRAINT chk_org_location_lon CHECK (longitude IS NULL OR (longitude >= -180 AND longitude <= 180))
);
CREATE INDEX idx_org_location_org_id ON organisation_location (organisation_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_org_location_city_id ON organisation_location (city_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_organisation_location_updated_at
    BEFORE UPDATE ON organisation_location
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. organisation_tax_identifier (Section 6 External Verification Boundary)
-- ----------------------------------------------------------------------------
CREATE TABLE organisation_tax_identifier (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE CASCADE,
    country_id              BIGINT       NOT NULL REFERENCES country(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    tax_identifier_type_id  BIGINT       NOT NULL REFERENCES lookup_tax_identifier_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    identifier_value        VARCHAR(80)  NOT NULL,
    verification_status_id  BIGINT       NOT NULL REFERENCES lookup_org_verification_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    external_lookup_ref     VARCHAR(150),
    idempotency_key         VARCHAR(100),
    verified_at             TIMESTAMPTZ,
    expires_at              TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_org_tax_id_country_type_val UNIQUE (country_id, tax_identifier_type_id, identifier_value),
    CONSTRAINT uq_org_tax_id_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_org_tax_id_dates CHECK (expires_at IS NULL OR verified_at IS NULL OR expires_at > verified_at)
);
CREATE INDEX idx_org_tax_id_org_id ON organisation_tax_identifier (organisation_id);

CREATE TRIGGER trg_organisation_tax_identifier_updated_at
    BEFORE UPDATE ON organisation_tax_identifier
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN organisation_tax_identifier.identifier_value IS '[Sensitive] Tax/registration identifier stored with country & type code; apply encryption/masking per security design.';

-- ----------------------------------------------------------------------------
-- 6. organisation_recruiter_mapping (Owning module; effective-dated per B34)
-- ----------------------------------------------------------------------------
CREATE TABLE organisation_recruiter_mapping (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    recruiter_user_id       BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assigned_by_user_id     BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    effective_from          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    effective_to            TIMESTAMPTZ,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_org_recruiter_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
);
CREATE INDEX idx_org_recruiter_active_lookup
    ON organisation_recruiter_mapping (recruiter_user_id, organisation_id, effective_from, effective_to)
    WHERE is_active = TRUE;
CREATE INDEX idx_org_recruiter_org_id
    ON organisation_recruiter_mapping (organisation_id)
    WHERE is_active = TRUE;

CREATE TRIGGER trg_organisation_recruiter_mapping_updated_at
    BEFORE UPDATE ON organisation_recruiter_mapping
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE organisation_recruiter_mapping IS 'Effective-dated recruiter-to-organisation mapping enforcing Section 3 recruiter company-scoped job access.';

-- ----------------------------------------------------------------------------
-- 7. organisation_verification_event (Append-only verification audit history)
-- ----------------------------------------------------------------------------
CREATE TABLE organisation_verification_event (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    verification_status_id  BIGINT       NOT NULL REFERENCES lookup_org_verification_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    provider_code           VARCHAR(60)  NOT NULL,
    external_ref            VARCHAR(150),
    response_summary        VARCHAR(500),
    occurred_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT
);
CREATE INDEX idx_org_verification_event_org_time ON organisation_verification_event (organisation_id, occurred_at DESC);

CREATE TRIGGER trg_org_verification_event_append_only
    BEFORE UPDATE OR DELETE ON organisation_verification_event
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();
