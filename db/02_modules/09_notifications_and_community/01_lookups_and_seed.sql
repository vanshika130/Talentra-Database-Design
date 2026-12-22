-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/09_notifications_and_community/01_lookups_and_seed.sql
-- Module: Notifications, Preferences and Community (Phase 4)
-- Purpose: Enumeration lookup tables & baseline seed data.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7) - Zero free-text enums.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_notification_channel (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_notif_channel_code UNIQUE (code)
);

CREATE TABLE lookup_delivery_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_delivery_status_code UNIQUE (code)
);

CREATE TABLE lookup_alert_frequency (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_alert_frequency_code UNIQUE (code)
);

CREATE TABLE lookup_reaction_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_reaction_type_code UNIQUE (code)
);

CREATE TABLE lookup_ticket_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_ticket_status_code UNIQUE (code)
);

CREATE TABLE lookup_ticket_priority (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    priority_rank   SMALLINT     NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_ticket_priority_code UNIQUE (code),
    CONSTRAINT chk_lookup_ticket_priority_rank CHECK (priority_rank BETWEEN 1 AND 10)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_notification_channel (code, name_label_key, sort_order) VALUES
    ('email', 'notif_channel.email', 1),
    ('sms', 'notif_channel.sms', 2),
    ('push', 'notif_channel.push', 3),
    ('in_app', 'notif_channel.in_app', 4),
    ('whatsapp', 'notif_channel.whatsapp', 5);

INSERT INTO lookup_delivery_status (code, name_label_key, sort_order) VALUES
    ('queued', 'delivery_status.queued', 1),
    ('sent', 'delivery_status.sent', 2),
    ('delivered', 'delivery_status.delivered', 3),
    ('read', 'delivery_status.read', 4),
    ('failed', 'delivery_status.failed', 5),
    ('bounced', 'delivery_status.bounced', 6),
    ('suppressed', 'delivery_status.suppressed', 7);

INSERT INTO lookup_alert_frequency (code, name_label_key, sort_order) VALUES
    ('instant', 'alert_freq.instant', 1),
    ('daily', 'alert_freq.daily', 2),
    ('weekly', 'alert_freq.weekly', 3),
    ('paused', 'alert_freq.paused', 4);

INSERT INTO lookup_reaction_type (code, name_label_key, sort_order) VALUES
    ('like', 'reaction.like', 1),
    ('celebrate', 'reaction.celebrate', 2),
    ('insightful', 'reaction.insightful', 3),
    ('helpful', 'reaction.helpful', 4),
    ('bookmark', 'reaction.bookmark', 5);

INSERT INTO lookup_ticket_status (code, name_label_key, sort_order) VALUES
    ('open', 'ticket_status.open', 1),
    ('in_progress', 'ticket_status.in_progress', 2),
    ('waiting_on_user', 'ticket_status.waiting_on_user', 3),
    ('resolved', 'ticket_status.resolved', 4),
    ('closed', 'ticket_status.closed', 5);

INSERT INTO lookup_ticket_priority (code, name_label_key, priority_rank, sort_order) VALUES
    ('low', 'ticket_priority.low', 1, 1),
    ('medium', 'ticket_priority.medium', 2, 2),
    ('high', 'ticket_priority.high', 3, 3),
    ('urgent', 'ticket_priority.urgent', 4, 4);
