-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/administration_verification.sql
-- Module: Administration (RBAC, Blocking, Partitioning & Audit Checks)
-- ============================================================================

-- 1. List partitions for Administration audit & error logs
SELECT
    parent.relname AS parent_table,
    child.relname  AS partition_name,
    pg_get_expr(child.relpartbound, child.oid) AS partition_range
FROM pg_inherits i
JOIN pg_class parent ON parent.oid = i.inhparent
JOIN pg_class child  ON child.oid  = i.inhrelid
WHERE parent.relname IN ('audit_event_log', 'system_error_log')
ORDER BY parent.relname, child.relname;

-- 2. Verify RBAC Matrix across all seeded roles & permissions
SELECT
    r.code AS role_code,
    COUNT(rp.permission_id) AS permission_count,
    STRING_AGG(p.code, ', ' ORDER BY p.code) AS permissions
FROM app_role r
LEFT JOIN role_permission rp ON rp.app_role_id = r.id
LEFT JOIN permission p ON p.id = rp.permission_id
GROUP BY r.code, r.sort_order
ORDER BY r.sort_order;

-- 3. Section 3 Block Check Example (returns only candidates who have NOT blocked viewer)
SELECT
    vc.candidate_profile_id,
    vc.public_slug,
    vc.first_name,
    vc.headline
FROM vw_discoverable_candidates vc
WHERE NOT fn_is_candidate_blocked(vc.candidate_profile_id, 1, 1)
LIMIT 20;

-- 4. Partition-Pruned Query: Audit Events in December 2026
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    ae.actor_user_id,
    aa.code AS action_code,
    ae.entity_name,
    ae.entity_id,
    ae.occurred_at
FROM audit_event_log ae
JOIN lookup_audit_action aa ON aa.id = ae.audit_action_id
WHERE ae.occurred_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND ae.occurred_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY ae.occurred_at DESC;

-- 5. Partition-Pruned Query: Critical System Errors in December 2026
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    sel.module_code,
    sel.error_code,
    sel.error_message,
    sel.occurred_at
FROM system_error_log sel
JOIN lookup_error_severity es ON es.id = sel.error_severity_id
WHERE es.code = 'critical'
  AND sel.occurred_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND sel.occurred_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY sel.occurred_at DESC;
