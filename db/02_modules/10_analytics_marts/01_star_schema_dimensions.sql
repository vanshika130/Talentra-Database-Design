-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/10_analytics_marts/01_star_schema_dimensions.sql
-- Module: Analytics Layer and Reporting Marts (Phase 4 - B49/B52/B55/B58)
-- Purpose: Conformed & SCD Type 2 dimensions prefixed with anl_dim_ to
--          distinguish analytical objects from OLTP tables (Rule Group 8).
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. anl_dim_date (Conformed calendar dimension, pre-populated 2026-2027)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_dim_date (
    date_key        INTEGER      PRIMARY KEY, -- YYYYMMDD
    calendar_date   DATE         NOT NULL UNIQUE,
    day_of_week     SMALLINT     NOT NULL,
    day_name        VARCHAR(12)  NOT NULL,
    week_of_year    SMALLINT     NOT NULL,
    month_number    SMALLINT     NOT NULL,
    month_name      VARCHAR(12)  NOT NULL,
    quarter_number  SMALLINT     NOT NULL,
    year_number     SMALLINT     NOT NULL,
    is_weekend      BOOLEAN      NOT NULL
);

INSERT INTO anl_dim_date (
    date_key, calendar_date, day_of_week, day_name, week_of_year,
    month_number, month_name, quarter_number, year_number, is_weekend
)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INTEGER,
    d::DATE,
    EXTRACT(ISODOW FROM d)::SMALLINT,
    TO_CHAR(d, 'FMDay'),
    EXTRACT(WEEK FROM d)::SMALLINT,
    EXTRACT(MONTH FROM d)::SMALLINT,
    TO_CHAR(d, 'FMMonth'),
    EXTRACT(QUARTER FROM d)::SMALLINT,
    EXTRACT(YEAR FROM d)::SMALLINT,
    EXTRACT(ISODOW FROM d) IN (6, 7)
FROM GENERATE_SERIES(DATE '2026-01-01', DATE '2027-12-31', INTERVAL '1 day') AS gs(d);

-- ----------------------------------------------------------------------------
-- 2. anl_dim_geography (Conformed city/state/country dimension)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_dim_geography (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_city_id      BIGINT       REFERENCES city(id) ON UPDATE CASCADE ON DELETE SET NULL,
    city_name           VARCHAR(120) NOT NULL,
    state_code          VARCHAR(20),
    country_iso_alpha2  CHAR(2)      NOT NULL,
    currency_code       CHAR(3)      NOT NULL,
    CONSTRAINT uq_anl_dim_geo_city UNIQUE (source_city_id)
);

-- ----------------------------------------------------------------------------
-- 3. anl_dim_organisation (SCD Type 2)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_dim_organisation (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_organisation_id  BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    account_id              BIGINT,
    display_name            VARCHAR(150) NOT NULL,
    organisation_type_code  VARCHAR(40),
    industry_code           VARCHAR(60),
    verification_status_code VARCHAR(40),
    effective_from          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    effective_to            TIMESTAMPTZ,
    is_current              BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_anl_dim_org_scd_dates CHECK (effective_to IS NULL OR effective_to > effective_from)
);
CREATE INDEX idx_anl_dim_org_source_current ON anl_dim_organisation (source_organisation_id, is_current);

-- ----------------------------------------------------------------------------
-- 4. anl_dim_job_requirement (SCD Type 2)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_dim_job_requirement (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_job_requirement_id   BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    source_organisation_id      BIGINT       NOT NULL,
    job_code                    VARCHAR(40)  NOT NULL,
    job_category_code           VARCHAR(40)  NOT NULL,
    employment_type_code        VARCHAR(40)  NOT NULL,
    work_type_code              VARCHAR(40)  NOT NULL,
    job_status_code             VARCHAR(40)  NOT NULL,
    publish_state_code          VARCHAR(40)  NOT NULL,
    is_open_to_consultants      BOOLEAN      NOT NULL,
    effective_from              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    effective_to                TIMESTAMPTZ,
    is_current                  BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_anl_dim_job_scd_dates CHECK (effective_to IS NULL OR effective_to > effective_from)
);
CREATE INDEX idx_anl_dim_job_source_current ON anl_dim_job_requirement (source_job_requirement_id, is_current);

-- ----------------------------------------------------------------------------
-- 5. anl_dim_candidate (SCD Type 2)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_dim_candidate (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_candidate_profile_id BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    total_experience_months     SMALLINT     NOT NULL,
    notice_period_code          VARCHAR(30),
    is_open_to_work             BOOLEAN      NOT NULL,
    completion_score_pct        NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    effective_from              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    effective_to                TIMESTAMPTZ,
    is_current                  BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_anl_dim_cand_scd_dates CHECK (effective_to IS NULL OR effective_to > effective_from)
);
CREATE INDEX idx_anl_dim_cand_source_current ON anl_dim_candidate (source_candidate_profile_id, is_current);

-- ----------------------------------------------------------------------------
-- 6. anl_dim_gig_worker (SCD Type 2)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_dim_gig_worker (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_gig_worker_id        BIGINT        NOT NULL REFERENCES gig_worker_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    default_pricing_type_code   VARCHAR(30),
    is_verified                 BOOLEAN       NOT NULL,
    is_available                BOOLEAN       NOT NULL,
    effective_from              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    effective_to                TIMESTAMPTZ,
    is_current                  BOOLEAN       NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_anl_dim_gig_worker_scd_dates CHECK (effective_to IS NULL OR effective_to > effective_from)
);
CREATE INDEX idx_anl_dim_gig_worker_source_current ON anl_dim_gig_worker (source_gig_worker_id, is_current);
