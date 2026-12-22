-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: 04_profile_queries.sql
-- Purpose: Verification, sample CRUD, partition-pruning EXPLAIN plans,
--          and recruiter search queries for the Profile module.
-- Note: Run manually after container initialization (not auto-executed).
-- ============================================================================

-- 1. Check all Profile module partitions and row counts
SELECT
    parent.relname AS parent_table,
    child.relname  AS partition_name,
    pg_get_expr(child.relpartbound, child.oid) AS partition_range
FROM pg_inherits i
JOIN pg_class parent ON parent.oid = i.inhparent
JOIN pg_class child  ON child.oid  = i.inhrelid
ORDER BY parent.relname, child.relname;

-- 2. Candidate Profile Summary View (fast overview)
SELECT *
FROM vw_candidate_profile_summary
WHERE is_open_to_work = TRUE
ORDER BY completion_score_pct DESC, updated_at DESC
LIMIT 20;

-- 3. Partition-Pruned Query: profile views in December 2026
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    candidate_profile_id,
    viewer_user_id,
    viewer_organisation_id,
    viewed_at
FROM candidate_profile_view_history
WHERE candidate_profile_id = 1
  AND viewed_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND viewed_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY viewed_at DESC;

-- 4. Partition-Pruned Query: candidate activity timeline (last 30 days window)
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    cal.id,
    et.code AS event_code,
    cal.occurred_at,
    cal.event_metadata
FROM candidate_activity_log cal
JOIN lookup_activity_event_type et ON et.id = cal.activity_event_type_id
WHERE cal.candidate_profile_id = 1
  AND cal.occurred_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND cal.occurred_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY cal.occurred_at DESC;

-- 5. Recruiter Skill Search: open-to-work candidates matching a skill & proficiency
SELECT
    cp.id,
    cp.first_name,
    cp.last_name,
    cp.headline,
    s.code AS skill_code,
    pl.code AS proficiency,
    cs.years_experience
FROM candidate_profile cp
JOIN candidate_skill cs ON cs.candidate_profile_id = cp.id
JOIN skill s ON s.id = cs.skill_id
JOIN lookup_proficiency_level pl ON pl.id = cs.proficiency_level_id
WHERE cp.deleted_at IS NULL
  AND cp.is_open_to_work = TRUE
  AND cp.is_discoverable = TRUE
  AND s.code = 'postgresql'
  AND pl.rank_value >= 3
ORDER BY cs.years_experience DESC NULLS LAST
LIMIT 50;

-- 6. Maintenance: add next 6 months of partitions ahead of schedule
-- SELECT fn_create_monthly_partitions('candidate_profile_view_history', DATE '2027-07-01', 6);
-- SELECT fn_create_monthly_partitions('candidate_activity_log', DATE '2027-07-01', 6);
