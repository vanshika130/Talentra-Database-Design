-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/10_analytics_marts/02_star_schema_facts_and_aggregates.sql
-- Module: Analytics Layer and Reporting Marts (Phase 4 - B49/B52/B55/B58)
-- Purpose: Fact tables (anl_fact_*) and daily aggregate marts (anl_agg_*).
-- Standards: Section 5 (Rule Group 8 analytical object prefixes)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. anl_fact_application (Grain: 1 row per job_application)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_fact_application (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_job_application_id   BIGINT       NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    applied_date_key            INTEGER      NOT NULL REFERENCES anl_dim_date(date_key),
    dim_organisation_id         BIGINT       NOT NULL REFERENCES anl_dim_organisation(id),
    dim_job_requirement_id      BIGINT       NOT NULL REFERENCES anl_dim_job_requirement(id),
    dim_candidate_id            BIGINT       NOT NULL REFERENCES anl_dim_candidate(id),
    dim_geography_id            BIGINT       REFERENCES anl_dim_geography(id),
    current_status_code         VARCHAR(40)  NOT NULL,
    hours_to_shortlist          NUMERIC(10,2),
    hours_to_interview          NUMERIC(10,2),
    hours_to_offer              NUMERIC(10,2),
    days_to_join                NUMERIC(10,2),
    is_joined                   BOOLEAN      NOT NULL DEFAULT FALSE,
    is_rejected                 BOOLEAN      NOT NULL DEFAULT FALSE,
    loaded_at                   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_anl_fact_app_source UNIQUE (source_job_application_id)
);
CREATE INDEX idx_anl_fact_app_date_org ON anl_fact_application (applied_date_key, dim_organisation_id);

-- ----------------------------------------------------------------------------
-- 2. anl_fact_gig_assignment (Grain: 1 row per gig_assignment)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_fact_gig_assignment (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_gig_assignment_id    BIGINT        NOT NULL REFERENCES gig_assignment(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assigned_date_key           INTEGER       NOT NULL REFERENCES anl_dim_date(date_key),
    dim_organisation_id         BIGINT        NOT NULL REFERENCES anl_dim_organisation(id),
    dim_gig_worker_id           BIGINT        NOT NULL REFERENCES anl_dim_gig_worker(id),
    dim_geography_id            BIGINT        REFERENCES anl_dim_geography(id),
    fulfilment_status_code      VARCHAR(40)   NOT NULL,
    reconciled_total_amount     NUMERIC(14,2),
    currency_code               CHAR(3),
    rating_score                NUMERIC(3,2),
    duration_hours              NUMERIC(10,2),
    loaded_at                   TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_anl_fact_gig_source UNIQUE (source_gig_assignment_id)
);
CREATE INDEX idx_anl_fact_gig_date_org ON anl_fact_gig_assignment (assigned_date_key, dim_organisation_id);

-- ----------------------------------------------------------------------------
-- 3. anl_fact_revenue_transaction (Grain: 1 row per payment_order)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_fact_revenue_transaction (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_payment_order_id     BIGINT        NOT NULL REFERENCES payment_order(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    transaction_date_key        INTEGER       NOT NULL REFERENCES anl_dim_date(date_key),
    dim_organisation_id         BIGINT        REFERENCES anl_dim_organisation(id),
    account_id                  BIGINT        NOT NULL REFERENCES account(id),
    payment_status_code         VARCHAR(40)   NOT NULL,
    gross_amount                NUMERIC(14,2) NOT NULL,
    refunded_amount             NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    net_amount                  NUMERIC(14,2) NOT NULL,
    currency_code               CHAR(3)       NOT NULL,
    loaded_at                   TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_anl_fact_rev_source UNIQUE (source_payment_order_id)
);
CREATE INDEX idx_anl_fact_rev_date ON anl_fact_revenue_transaction (transaction_date_key);

-- ----------------------------------------------------------------------------
-- 4. anl_fact_profile_engagement (Grain: daily per candidate + organisation)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_fact_profile_engagement (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    activity_date_key           INTEGER      NOT NULL REFERENCES anl_dim_date(date_key),
    dim_candidate_id            BIGINT       NOT NULL REFERENCES anl_dim_candidate(id),
    dim_organisation_id         BIGINT       REFERENCES anl_dim_organisation(id),
    profile_view_count          INTEGER      NOT NULL DEFAULT 0,
    profile_download_count      INTEGER      NOT NULL DEFAULT 0,
    outreach_sent_count         INTEGER      NOT NULL DEFAULT 0,
    credits_consumed            NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    loaded_at                   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_anl_fact_engagement_grain UNIQUE (activity_date_key, dim_candidate_id, dim_organisation_id)
);

-- ----------------------------------------------------------------------------
-- 5. anl_agg_daily_hiring_pipeline (Pre-aggregated daily funnel KPIs)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_agg_daily_hiring_pipeline (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    date_key                    INTEGER      NOT NULL REFERENCES anl_dim_date(date_key),
    dim_organisation_id         BIGINT       NOT NULL REFERENCES anl_dim_organisation(id),
    job_category_code           VARCHAR(40)  NOT NULL,
    applications_count          INTEGER      NOT NULL DEFAULT 0,
    shortlisted_count           INTEGER      NOT NULL DEFAULT 0,
    interviewed_count           INTEGER      NOT NULL DEFAULT 0,
    offered_count               INTEGER      NOT NULL DEFAULT 0,
    joined_count                INTEGER      NOT NULL DEFAULT 0,
    rejected_count              INTEGER      NOT NULL DEFAULT 0,
    refreshed_at                TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_anl_agg_pipeline_grain UNIQUE (date_key, dim_organisation_id, job_category_code)
);

-- ----------------------------------------------------------------------------
-- 6. anl_agg_daily_gig_marketplace (Pre-aggregated daily gig KPIs)
-- ----------------------------------------------------------------------------
CREATE TABLE anl_agg_daily_gig_marketplace (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    date_key                    INTEGER       NOT NULL REFERENCES anl_dim_date(date_key),
    dim_organisation_id         BIGINT        NOT NULL REFERENCES anl_dim_organisation(id),
    gig_requests_opened         INTEGER       NOT NULL DEFAULT 0,
    gig_applications_received   INTEGER       NOT NULL DEFAULT 0,
    gig_assignments_created     INTEGER       NOT NULL DEFAULT 0,
    total_reconciled_earnings   NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    currency_code               CHAR(3),
    avg_rating_score            NUMERIC(3,2),
    refreshed_at                TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_anl_agg_gig_grain UNIQUE (date_key, dim_organisation_id)
);
