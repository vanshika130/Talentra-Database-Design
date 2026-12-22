-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/licences_devices_sessions_verification.sql
-- Module: Licences, Seats, Devices and Sessions
-- ============================================================================

-- 1. Check licence seat utilization
SELECT * FROM vw_licence_seat_utilization ORDER BY licence_id;

-- 2. Inspect active sessions excluded/included against device limit
SELECT * FROM vw_active_user_device_sessions ORDER BY app_user_id, started_at DESC;

-- 3. Check monthly partitions on login_attempt
SELECT
    parent.relname AS parent_table,
    child.relname  AS partition_name,
    pg_get_expr(child.relpartbound, child.oid) AS partition_range
FROM pg_inherits i
JOIN pg_class parent ON parent.oid = i.inhparent
JOIN pg_class child  ON child.oid  = i.inhrelid
WHERE parent.relname = 'login_attempt'
ORDER BY child.relname;

-- 4. Partition-pruned failed login audit (Dec 2026)
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    la.attempted_email,
    lo.code AS outcome_code,
    la.ip_address,
    la.attempted_at
FROM login_attempt la
JOIN lookup_login_outcome lo ON lo.id = la.login_outcome_id
WHERE lo.code IN ('invalid_credentials', 'device_limit_exceeded')
  AND la.attempted_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND la.attempted_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY la.attempted_at DESC;
