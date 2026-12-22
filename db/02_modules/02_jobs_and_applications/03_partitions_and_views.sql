-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/02_jobs_and_applications/03_partitions_and_views.sql
-- Module: Jobs and Applications (Common Module - Phase 1)
-- Purpose: Monthly RANGE-partitioned append-only history tables & read views.
-- Standards: Section 5 (Rule Groups 1, 2, 4, 8, 10)
-- Partition Naming Pattern: part_<table>_YYYY_MM (+ part_<table>_default)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. application_status_history (RANGE partitioned monthly on changed_at)
--    Append-only audit trail of every pipeline stage transition.
-- ----------------------------------------------------------------------------
CREATE TABLE application_status_history (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY,
    job_application_id      BIGINT       NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    from_status_id          BIGINT       REFERENCES lookup_application_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    to_status_id            BIGINT       NOT NULL REFERENCES lookup_application_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    changed_by_user_id      BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    change_reason           VARCHAR(500),
    changed_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_application_status_history PRIMARY KEY (id, changed_at)
) PARTITION BY RANGE (changed_at);

CREATE INDEX idx_app_status_history_app_time
    ON application_status_history (job_application_id, changed_at DESC);
CREATE INDEX idx_app_status_history_to_status_time
    ON application_status_history (to_status_id, changed_at DESC);

CREATE TRIGGER trg_application_status_history_append_only
    BEFORE UPDATE OR DELETE ON application_status_history
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE application_status_history IS 'Append-only monthly RANGE-partitioned audit trail of application status transitions.';

-- ----------------------------------------------------------------------------
-- 2. candidate_job_search_history (RANGE partitioned monthly on searched_at)
--    High-volume append-only candidate search log (Tier 2).
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_job_search_history (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    query_text              VARCHAR(300),
    filter_payload          JSONB,
    result_count            INTEGER      NOT NULL DEFAULT 0,
    searched_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_candidate_job_search_history PRIMARY KEY (id, searched_at),
    CONSTRAINT chk_candidate_search_result_count CHECK (result_count >= 0)
) PARTITION BY RANGE (searched_at);

CREATE INDEX idx_candidate_job_search_profile_time
    ON candidate_job_search_history (candidate_profile_id, searched_at DESC);

CREATE TRIGGER trg_candidate_job_search_history_append_only
    BEFORE UPDATE OR DELETE ON candidate_job_search_history
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE candidate_job_search_history IS 'Append-only monthly RANGE-partitioned log of candidate job searches.';
COMMENT ON COLUMN candidate_job_search_history.query_text IS '[Personal] Search keywords entered by the candidate.';

-- Create 8 monthly partitions (2026-11 through 2027-06) + default safety partitions
SELECT fn_create_monthly_partitions('application_status_history', DATE '2026-11-01', 8);
CREATE TABLE part_application_status_history_default
    PARTITION OF application_status_history DEFAULT;

SELECT fn_create_monthly_partitions('candidate_job_search_history', DATE '2026-11-01', 8);
CREATE TABLE part_candidate_job_search_history_default
    PARTITION OF candidate_job_search_history DEFAULT;

-- ----------------------------------------------------------------------------
-- 3. Read Views (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_job_pipeline_summary AS
SELECT
    jr.id AS job_requirement_id,
    jr.organisation_id,
    jr.job_code,
    jr.title_text,
    jc.code AS job_category_code,
    js.code AS job_status_code,
    ps.code AS publish_state_code,
    jr.is_open_to_consultants,
    jr.total_positions,
    jr.filled_positions,
    COUNT(ja.id) AS total_applications,
    COUNT(ja.id) FILTER (WHERE las.code = 'applied') AS applied_count,
    COUNT(ja.id) FILTER (WHERE las.code = 'under_review') AS under_review_count,
    COUNT(ja.id) FILTER (WHERE las.code = 'shortlisted') AS shortlisted_count,
    COUNT(ja.id) FILTER (WHERE las.code = 'interviewed') AS interviewed_count,
    COUNT(ja.id) FILTER (WHERE las.code = 'offered') AS offered_count,
    COUNT(ja.id) FILTER (WHERE las.code = 'joined') AS joined_count,
    COUNT(ja.id) FILTER (WHERE las.code = 'rejected') AS rejected_count,
    jr.updated_at
FROM job_requirement jr
JOIN lookup_job_category jc ON jc.id = jr.job_category_id
JOIN lookup_job_status js ON js.id = jr.job_status_id
JOIN lookup_publish_state ps ON ps.id = jr.publish_state_id
LEFT JOIN job_application ja ON ja.job_requirement_id = jr.id AND ja.deleted_at IS NULL
LEFT JOIN lookup_application_status las ON las.id = ja.application_status_id
WHERE jr.deleted_at IS NULL
GROUP BY jr.id, jc.code, js.code, ps.code;

CREATE OR REPLACE VIEW vw_candidate_application_overview AS
SELECT
    ja.id AS job_application_id,
    ja.candidate_profile_id,
    ja.job_requirement_id,
    jr.job_code,
    jr.title_text AS job_title,
    o.display_name AS employer_name,
    las.code AS application_status_code,
    las.stage_order,
    ja.applied_at,
    ja.last_status_changed_at
FROM job_application ja
JOIN job_requirement jr ON jr.id = ja.job_requirement_id
JOIN organisation o ON o.id = jr.organisation_id
JOIN lookup_application_status las ON las.id = ja.application_status_id
WHERE ja.deleted_at IS NULL
  AND jr.deleted_at IS NULL;
