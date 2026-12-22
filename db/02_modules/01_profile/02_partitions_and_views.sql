-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: 03_profile_partitions.sql
-- Purpose: High-volume RANGE-partitioned append-only tables for Profile module,
--          automated monthly partition generator, and read-optimized summary view.
-- Standards: Section 5 (Rule Groups 1, 2, 4, 8, 10)
-- Partition Naming Pattern: part_<table>_YYYY_MM (+ part_<table>_default)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. candidate_profile_view_history (RANGE partitioned by viewed_at, monthly)
--    Designed for high write throughput & fast retention pruning at 10M+ scale.
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_profile_view_history (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    viewer_user_id          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    viewer_organisation_id  BIGINT       REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    viewed_at               TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    source_channel          VARCHAR(40),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_candidate_profile_view_history PRIMARY KEY (id, viewed_at)
) PARTITION BY RANGE (viewed_at);

CREATE INDEX idx_profile_view_candidate_time
    ON candidate_profile_view_history (candidate_profile_id, viewed_at DESC);
CREATE INDEX idx_profile_view_viewer_time
    ON candidate_profile_view_history (viewer_user_id, viewed_at DESC);
CREATE INDEX idx_profile_view_org_time
    ON candidate_profile_view_history (viewer_organisation_id, viewed_at DESC)
    WHERE viewer_organisation_id IS NOT NULL;

CREATE TRIGGER trg_candidate_profile_view_history_append_only
    BEFORE UPDATE OR DELETE ON candidate_profile_view_history
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE candidate_profile_view_history IS 'Append-only monthly RANGE-partitioned log of employer/recruiter profile views.';

-- ----------------------------------------------------------------------------
-- 2. candidate_activity_log (RANGE partitioned by occurred_at, monthly)
--    Stores candidate login, profile update, resume download, and similar events.
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_activity_log (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    activity_event_type_id  BIGINT       NOT NULL REFERENCES lookup_activity_event_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    occurred_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    ip_address              INET,
    device_ref              VARCHAR(120),
    event_metadata          JSONB,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_candidate_activity_log PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);

CREATE INDEX idx_candidate_activity_profile_time
    ON candidate_activity_log (candidate_profile_id, occurred_at DESC);
CREATE INDEX idx_candidate_activity_event_time
    ON candidate_activity_log (activity_event_type_id, occurred_at DESC);

CREATE TRIGGER trg_candidate_activity_log_append_only
    BEFORE UPDATE OR DELETE ON candidate_activity_log
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE candidate_activity_log IS 'Append-only monthly RANGE-partitioned candidate activity audit log.';
COMMENT ON COLUMN candidate_activity_log.ip_address IS '[Personal] Client IP stored using native PostgreSQL INET type.';

-- ----------------------------------------------------------------------------
-- 3. Helper Function: create monthly partitions safely (idempotent)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_create_monthly_partitions(
    p_parent_table  TEXT,
    p_start_month   DATE,
    p_months_ahead  INTEGER
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_month_start   DATE;
    v_month_end     DATE;
    v_part_name     TEXT;
    i               INTEGER;
BEGIN
    FOR i IN 0..(p_months_ahead - 1) LOOP
        v_month_start := (DATE_TRUNC('month', p_start_month) + (i || ' month')::INTERVAL)::DATE;
        v_month_end   := (v_month_start + INTERVAL '1 month')::DATE;
        v_part_name   := FORMAT('part_%s_%s', p_parent_table, TO_CHAR(v_month_start, 'YYYY_MM'));

        IF TO_REGCLASS(v_part_name) IS NULL THEN
            EXECUTE FORMAT(
                'CREATE TABLE %I PARTITION OF %I FOR VALUES FROM (%L) TO (%L)',
                v_part_name,
                p_parent_table,
                v_month_start::TIMESTAMPTZ,
                v_month_end::TIMESTAMPTZ
            );
        END IF;
    END LOOP;
END;
$$;

-- Create 8 monthly partitions (2026-11 through 2027-06) + default safety partitions
SELECT fn_create_monthly_partitions('candidate_profile_view_history', DATE '2026-11-01', 8);
CREATE TABLE part_candidate_profile_view_history_default
    PARTITION OF candidate_profile_view_history DEFAULT;

SELECT fn_create_monthly_partitions('candidate_activity_log', DATE '2026-11-01', 8);
CREATE TABLE part_candidate_activity_log_default
    PARTITION OF candidate_activity_log DEFAULT;

-- ----------------------------------------------------------------------------
-- 4. Read View: vw_candidate_profile_summary (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_candidate_profile_summary AS
SELECT
    cp.id AS candidate_profile_id,
    cp.public_slug,
    cp.first_name,
    cp.last_name,
    cp.headline,
    c.name_text AS primary_city,
    cp.total_experience_months,
    np.code AS notice_period_code,
    cp.expected_min_salary,
    cp.expected_max_salary,
    cp.expected_currency_code,
    cp.is_open_to_work,
    cp.is_discoverable,
    COALESCE(cpc.total_score_pct, 0.00) AS completion_score_pct,
    (SELECT COUNT(*) FROM candidate_skill cs WHERE cs.candidate_profile_id = cp.id) AS skill_count,
    (SELECT COUNT(*) FROM candidate_education ce WHERE ce.candidate_profile_id = cp.id AND ce.deleted_at IS NULL) AS education_count,
    (SELECT COUNT(*) FROM candidate_work_experience cwe WHERE cwe.candidate_profile_id = cp.id AND cwe.deleted_at IS NULL) AS experience_count,
    (SELECT COUNT(*) FROM candidate_resume_version crv WHERE crv.candidate_profile_id = cp.id AND crv.deleted_at IS NULL) AS resume_version_count,
    cp.updated_at
FROM candidate_profile cp
LEFT JOIN city c ON c.id = cp.primary_city_id
LEFT JOIN lookup_notice_period np ON np.id = cp.notice_period_id
LEFT JOIN candidate_profile_completion cpc ON cpc.candidate_profile_id = cp.id
WHERE cp.deleted_at IS NULL;
