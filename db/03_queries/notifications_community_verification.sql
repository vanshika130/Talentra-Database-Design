-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/notifications_community_verification.sql
-- Module: Notifications, Preferences and Community
-- ============================================================================

-- 1. Delivery summary by channel & status
SELECT * FROM vw_notification_delivery_summary ORDER BY channel_code, delivery_status_code;

-- 2. Top-level community posts with reply & reaction counts
SELECT * FROM vw_community_post_engagement ORDER BY created_at DESC LIMIT 20;

-- 3. Partition-pruned notification deliveries (Dec 2026)
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    nd.notification_id,
    nc.code AS channel_code,
    ds.code AS status_code,
    nd.queued_at
FROM notification_delivery nd
JOIN lookup_notification_channel nc ON nc.id = nd.notification_channel_id
JOIN lookup_delivery_status ds ON ds.id = nd.delivery_status_id
WHERE nd.queued_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND nd.queued_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY nd.queued_at DESC;
