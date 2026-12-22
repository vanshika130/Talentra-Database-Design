-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/analytics_marts_verification.sql
-- Module: Analytics Layer and Reporting Marts
-- ============================================================================

-- 1. Refresh & read executive KPI snapshot materialized view
SELECT anl_fn_refresh_kpi_marts();
SELECT * FROM anl_mv_platform_kpi_snapshot;

-- 2. Verify calendar dimension coverage
SELECT MIN(calendar_date) AS min_date, MAX(calendar_date) AS max_date, COUNT(*) AS total_days
FROM anl_dim_date;

-- 3. Daily hiring funnel trend
SELECT
    d.calendar_date,
    p.job_category_code,
    SUM(p.applications_count) AS applications,
    SUM(p.shortlisted_count) AS shortlisted,
    SUM(p.joined_count) AS joined
FROM anl_agg_daily_hiring_pipeline p
JOIN anl_dim_date d ON d.date_key = p.date_key
GROUP BY d.calendar_date, p.job_category_code
ORDER BY d.calendar_date DESC
LIMIT 30;
