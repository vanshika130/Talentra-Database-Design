-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/10_analytics_marts/03_refresh_views_and_helpers.sql
-- Module: Analytics Layer and Reporting Marts (Phase 4)
-- Purpose: Executive KPI materialized view (permanent + gig + revenue +
--          engagement) and one-call refresh helper function.
-- Standards: Section 5 (Rule Group 8 prefix: anl_mv_, anl_fn_)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE MATERIALIZED VIEW anl_mv_platform_kpi_snapshot AS
SELECT
    NOW() AS snapshot_at,
    (SELECT COUNT(*) FROM candidate_profile WHERE deleted_at IS NULL) AS active_candidates,
    (SELECT COUNT(*) FROM organisation WHERE deleted_at IS NULL) AS active_organisations,
    (SELECT COUNT(*) FROM job_requirement WHERE deleted_at IS NULL) AS active_job_requirements,
    (SELECT COUNT(*) FROM job_application WHERE deleted_at IS NULL) AS total_job_applications,
    (SELECT COUNT(*) FROM gig_worker_profile WHERE deleted_at IS NULL) AS active_gig_workers,
    (SELECT COUNT(*) FROM gig_request WHERE deleted_at IS NULL) AS active_gig_requests,
    (SELECT COUNT(*) FROM gig_assignment WHERE is_active = TRUE) AS active_gig_assignments,
    (SELECT COUNT(*) FROM licence) AS total_licences,
    (SELECT COUNT(*) FROM subscription) AS total_subscriptions,
    (SELECT COALESCE(SUM(amount), 0.00) FROM payment_order) AS gross_payment_volume;

CREATE OR REPLACE FUNCTION anl_fn_refresh_kpi_marts()
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW anl_mv_platform_kpi_snapshot;
END;
$$;
