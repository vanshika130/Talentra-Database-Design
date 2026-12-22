-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/organisation_account_verification.sql
-- Module: Organisation and Account (Hierarchy, Verification & Recruiter Scope)
-- ============================================================================

-- 1. Inspect organisation hierarchy tree
SELECT *
FROM vw_organisation_hierarchy
ORDER BY root_organisation_id, hierarchy_depth, organisation_id;

-- 2. Verify active recruiter-to-organisation mappings
SELECT
    orm.organisation_id,
    o.display_name AS organisation_name,
    orm.recruiter_user_id,
    u.account_email AS recruiter_email,
    orm.effective_from,
    orm.effective_to
FROM organisation_recruiter_mapping orm
JOIN organisation o ON o.id = orm.organisation_id
JOIN app_user u ON u.id = orm.recruiter_user_id
WHERE orm.is_active = TRUE
  AND orm.effective_from <= NOW()
  AND (orm.effective_to IS NULL OR orm.effective_to >= NOW())
ORDER BY o.display_name, u.account_email;

-- 3. Section 3 Recruiter Job Visibility Check
SELECT *
FROM vw_recruiter_accessible_jobs
WHERE recruiter_user_id = 1
ORDER BY job_requirement_id;

-- 4. Organisation tax verification status summary
SELECT
    o.display_name,
    c.iso_alpha2 AS country_code,
    tit.code AS tax_id_type,
    ovs.code AS verification_status,
    oti.verified_at
FROM organisation_tax_identifier oti
JOIN organisation o ON o.id = oti.organisation_id
JOIN country c ON c.id = oti.country_id
JOIN lookup_tax_identifier_type tit ON tit.id = oti.tax_identifier_type_id
JOIN lookup_org_verification_status ovs ON ovs.id = oti.verification_status_id
ORDER BY o.display_name, c.iso_alpha2;
