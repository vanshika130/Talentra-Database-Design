-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/09_notifications_and_community/03_partitions_and_views.sql
-- Module: Notifications, Preferences and Community (Phase 4)
-- Purpose: High-volume monthly RANGE-partitioned notification_delivery (B57/B73)
--          and social_share_event (Section 6 boundary), plus read views.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. notification_delivery (RANGE partitioned monthly on queued_at, append-only)
-- ----------------------------------------------------------------------------
CREATE TABLE notification_delivery (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY,
    notification_id         BIGINT       NOT NULL REFERENCES notification(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    notification_channel_id BIGINT       NOT NULL REFERENCES lookup_notification_channel(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    delivery_status_id      BIGINT       NOT NULL REFERENCES lookup_delivery_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    provider_code           VARCHAR(60)  NOT NULL,
    external_message_ref    VARCHAR(150),
    idempotency_key         VARCHAR(100) NOT NULL,
    error_code              VARCHAR(60),
    queued_at               TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    delivered_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_notification_delivery PRIMARY KEY (id, queued_at)
) PARTITION BY RANGE (queued_at);

CREATE INDEX idx_notif_delivery_notif_time ON notification_delivery (notification_id, queued_at DESC);
CREATE INDEX idx_notif_delivery_status_time ON notification_delivery (delivery_status_id, queued_at DESC);

CREATE TRIGGER trg_notification_delivery_append_only
    BEFORE UPDATE OR DELETE ON notification_delivery
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

SELECT fn_create_monthly_partitions('notification_delivery', DATE '2026-11-01', 8);
CREATE TABLE part_notification_delivery_default
    PARTITION OF notification_delivery DEFAULT;

-- ----------------------------------------------------------------------------
-- 2. social_share_event (Section 6 boundary: outbound share events only)
-- ----------------------------------------------------------------------------
CREATE TABLE social_share_event (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY,
    actor_user_id           BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    platform_code           VARCHAR(40)  NOT NULL,
    entity_name             VARCHAR(60)  NOT NULL,
    entity_id               BIGINT       NOT NULL,
    outbound_url            VARCHAR(500) NOT NULL,
    shared_at               TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_social_share_event PRIMARY KEY (id, shared_at)
) PARTITION BY RANGE (shared_at);

CREATE INDEX idx_social_share_entity_time ON social_share_event (entity_name, entity_id, shared_at DESC);

CREATE TRIGGER trg_social_share_event_append_only
    BEFORE UPDATE OR DELETE ON social_share_event
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

SELECT fn_create_monthly_partitions('social_share_event', DATE '2026-11-01', 8);
CREATE TABLE part_social_share_event_default
    PARTITION OF social_share_event DEFAULT;

-- ----------------------------------------------------------------------------
-- 3. Read Views (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_notification_delivery_summary AS
SELECT
    nc.code AS channel_code,
    ds.code AS delivery_status_code,
    COUNT(nd.id) AS total_deliveries
FROM notification_delivery nd
JOIN lookup_notification_channel nc ON nc.id = nd.notification_channel_id
JOIN lookup_delivery_status ds ON ds.id = nd.delivery_status_id
GROUP BY nc.code, ds.code;

CREATE OR REPLACE VIEW vw_community_post_engagement AS
SELECT
    cp.id AS community_post_id,
    cp.author_user_id,
    cp.title_text,
    cp.created_at,
    (SELECT COUNT(*) FROM community_post r WHERE r.parent_post_id = cp.id AND r.deleted_at IS NULL) AS reply_count,
    (SELECT COUNT(*) FROM community_post_reaction pr WHERE pr.community_post_id = cp.id) AS reaction_count
FROM community_post cp
WHERE cp.parent_post_id IS NULL
  AND cp.deleted_at IS NULL;
