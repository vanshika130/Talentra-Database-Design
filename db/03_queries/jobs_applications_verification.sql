-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/jobs_applications_verification.sql
-- Module: Jobs and Applications (Verification & Performance Queries)
-- ============================================================================

-- 1. List partitions for Jobs and Applications
SELECT
    parent.relname AS parent_table,
    child.relname  AS partition_name,
    pg_get_expr(child.relpartbound, child.oid) AS partition_range
FROM pg_inherits i
JOIN pg_class parent ON parent.oid = i.inhparent
JOIN pg_class child  ON child.oid  = i.inhrelid
WHERE parent.relname IN ('application_status_history', 'candidate_job_search_history')
ORDER BY parent.relname, child.relname;

-- 2. Employer/Recruiter Pipeline Summary View
SELECT *
FROM vw_job_pipeline_summary
ORDER BY updated_at DESC
LIMIT 20;

-- 3. Consultant-Safe Open Requirements Query (Section 3 access rule)
SELECT
    jr.id,
    jr.job_code,
    jr.title_text,
    jr.total_positions,
    jr.filled_positions,
    jr.min_salary,
    jr.max_salary,
    jr.currency_code
FROM job_requirement jr
JOIN lookup_job_status js ON js.id = jr.job_status_id
JOIN lookup_publish_state ps ON ps.id = jr.publish_state_id
WHERE jr.deleted_at IS NULL
  AND jr.is_open_to_consultants = TRUE
  AND js.code = 'open'
  AND ps.code = 'published'
ORDER BY jr.published_at DESC NULLS LAST;

-- 4. Partition-Pruned Query: Application Status Transitions (Dec 2026)
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    ash.job_application_id,
    from_st.code AS from_status,
    to_st.code   AS to_status,
    ash.changed_at
FROM application_status_history ash
LEFT JOIN lookup_application_status from_st ON from_st.id = ash.from_status_id
JOIN lookup_application_status to_st ON to_st.id = ash.to_status_id
WHERE ash.job_application_id = 1
  AND ash.changed_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND ash.changed_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY ash.changed_at DESC;

-- 5. Partition-Pruned Query: Candidate Job Search History (Dec 2026)
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    candidate_profile_id,
    query_text,
    result_count,
    searched_at
FROM candidate_job_search_history
WHERE candidate_profile_id = 1
  AND searched_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND searched_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY searched_at DESC;
