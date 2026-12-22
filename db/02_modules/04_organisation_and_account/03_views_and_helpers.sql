-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/04_organisation_and_account/03_views_and_helpers.sql
-- Module: Organisation and Account (Phase 2)
-- Purpose: Recursive organisation hierarchy view and Section 3 recruiter
--          company-scoped access enforcement helper & view.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. Section 3 Helper: fn_can_recruiter_access_job()
--    Returns TRUE only when recruiter has an active, effective-dated mapping
--    to the organisation owning the specified job_requirement.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_can_recruiter_access_job(
    p_recruiter_user_id  BIGINT,
    p_job_requirement_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM job_requirement jr
        JOIN organisation_recruiter_mapping orm
          ON orm.organisation_id = jr.organisation_id
        WHERE jr.id = p_job_requirement_id
          AND jr.deleted_at IS NULL
          AND orm.recruiter_user_id = p_recruiter_user_id
          AND orm.is_active = TRUE
          AND orm.effective_from <= NOW()
          AND (orm.effective_to IS NULL OR orm.effective_to >= NOW())
    );
$$;

-- ----------------------------------------------------------------------------
-- 2. Recursive CTE View: vw_organisation_hierarchy (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_organisation_hierarchy AS
WITH RECURSIVE org_tree AS (
    SELECT
        o.id,
        o.account_id,
        o.parent_organisation_id,
        o.display_name,
        o.id AS root_organisation_id,
        0 AS hierarchy_depth,
        o.display_name::TEXT AS hierarchy_path
    FROM organisation o
    WHERE o.parent_organisation_id IS NULL
      AND o.deleted_at IS NULL

    UNION ALL

    SELECT
        child.id,
        child.account_id,
        child.parent_organisation_id,
        child.display_name,
        parent.root_organisation_id,
        parent.hierarchy_depth + 1,
        parent.hierarchy_path || ' > ' || child.display_name
    FROM organisation child
    JOIN org_tree parent ON child.parent_organisation_id = parent.id
    WHERE child.deleted_at IS NULL
)
SELECT
    id AS organisation_id,
    account_id,
    parent_organisation_id,
    root_organisation_id,
    display_name,
    hierarchy_depth,
    hierarchy_path
FROM org_tree;

-- ----------------------------------------------------------------------------
-- 3. Recruiter Scoped Jobs View: vw_recruiter_accessible_jobs
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_recruiter_accessible_jobs AS
SELECT
    orm.recruiter_user_id,
    jr.id AS job_requirement_id,
    jr.organisation_id,
    o.display_name AS organisation_name,
    jr.job_code,
    jr.title_text,
    jr.total_positions,
    jr.filled_positions,
    jr.is_open_to_consultants,
    orm.effective_from,
    orm.effective_to
FROM organisation_recruiter_mapping orm
JOIN organisation o ON o.id = orm.organisation_id AND o.deleted_at IS NULL
JOIN job_requirement jr ON jr.organisation_id = orm.organisation_id AND jr.deleted_at IS NULL
WHERE orm.is_active = TRUE
  AND orm.effective_from <= NOW()
  AND (orm.effective_to IS NULL OR orm.effective_to >= NOW());
