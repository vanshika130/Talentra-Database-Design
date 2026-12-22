-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/09_notifications_and_community/02_tables.sql
-- Module: Notifications, Preferences and Community (Phase 4)
-- Scope: Notification/job alert/language/privacy preferences, notifications,
--        community posts & reactions, support tickets, FAQs, and referral events.
-- Standards: Section 5 (Rule Groups 1-7), Section 6, Backlog B48/B51/B54
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. User Preferences (Notification, Job Alert, Language, Privacy)
-- ----------------------------------------------------------------------------
CREATE TABLE user_notification_preference (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    notification_channel_id BIGINT       NOT NULL REFERENCES lookup_notification_channel(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    event_code              VARCHAR(80)  NOT NULL,
    is_enabled              BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_notif_pref UNIQUE (app_user_id, notification_channel_id, event_code)
);

CREATE TRIGGER trg_user_notif_pref_updated_at
    BEFORE UPDATE ON user_notification_preference
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE user_job_alert_preference (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    alert_frequency_id      BIGINT       NOT NULL REFERENCES lookup_alert_frequency(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    alert_name              VARCHAR(120) NOT NULL,
    filter_criteria_json    JSONB        NOT NULL,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    last_sent_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT
);
CREATE INDEX idx_user_job_alert_active ON user_job_alert_preference (app_user_id, alert_frequency_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_user_job_alert_pref_updated_at
    BEFORE UPDATE ON user_job_alert_preference
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE user_language_preference (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    language_id             BIGINT       NOT NULL REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_language_pref UNIQUE (app_user_id)
);

CREATE TABLE user_privacy_setting (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id                 BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    show_email_to_employers     BOOLEAN      NOT NULL DEFAULT FALSE,
    show_phone_to_employers     BOOLEAN      NOT NULL DEFAULT FALSE,
    allow_recruiter_outreach    BOOLEAN      NOT NULL DEFAULT TRUE,
    allow_public_indexing       BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_privacy_setting UNIQUE (app_user_id)
);

CREATE TRIGGER trg_user_privacy_setting_updated_at
    BEFORE UPDATE ON user_privacy_setting
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 2. notification (Header record; deliveries live in partitioned table)
-- ----------------------------------------------------------------------------
CREATE TABLE notification (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    recipient_user_id       BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    event_code              VARCHAR(80)  NOT NULL,
    title_text              VARCHAR(200) NOT NULL,
    body_summary            VARCHAR(1000),
    reference_entity_name   VARCHAR(80),
    reference_entity_id     BIGINT,
    is_read                 BOOLEAN      NOT NULL DEFAULT FALSE,
    read_at                 TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT
);
CREATE INDEX idx_notification_recipient_unread ON notification (recipient_user_id, created_at DESC) WHERE is_read = FALSE;

CREATE TRIGGER trg_notification_updated_at
    BEFORE UPDATE ON notification
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN notification.body_summary IS '[Personal] Concise notification summary only; do not retain full message bodies longer than required for audit (Section 6).';

-- ----------------------------------------------------------------------------
-- 3. community_post & community_post_reaction (Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE community_post (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    author_user_id          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    parent_post_id          BIGINT       REFERENCES community_post(id) ON UPDATE CASCADE ON DELETE CASCADE,
    content_language_id     BIGINT       REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    title_text              VARCHAR(200),
    body_text               TEXT         NOT NULL,
    is_pinned               BOOLEAN      NOT NULL DEFAULT FALSE,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT chk_community_post_not_self_parent CHECK (parent_post_id IS NULL OR parent_post_id <> id)
);
CREATE INDEX idx_community_post_author_time ON community_post (author_user_id, created_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_community_post_parent_id ON community_post (parent_post_id) WHERE parent_post_id IS NOT NULL AND deleted_at IS NULL;

CREATE TRIGGER trg_community_post_updated_at
    BEFORE UPDATE ON community_post
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE community_post_reaction (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    community_post_id       BIGINT       NOT NULL REFERENCES community_post(id) ON UPDATE CASCADE ON DELETE CASCADE,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    reaction_type_id        BIGINT       NOT NULL REFERENCES lookup_reaction_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_community_post_reaction UNIQUE (community_post_id, app_user_id, reaction_type_id)
);

-- ----------------------------------------------------------------------------
-- 4. support_ticket & faq_entry (Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE support_ticket (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticket_code             VARCHAR(40)  NOT NULL,
    requester_user_id       BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assigned_to_user_id     BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ticket_status_id        BIGINT       NOT NULL REFERENCES lookup_ticket_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ticket_priority_id      BIGINT       NOT NULL REFERENCES lookup_ticket_priority(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    subject_text            VARCHAR(200) NOT NULL,
    description_text        TEXT         NOT NULL,
    resolved_at             TIMESTAMPTZ,
    closed_at               TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_support_ticket_code UNIQUE (ticket_code)
);
CREATE INDEX idx_support_ticket_status_priority ON support_ticket (ticket_status_id, ticket_priority_id);
CREATE INDEX idx_support_ticket_requester ON support_ticket (requester_user_id, created_at DESC);

CREATE TRIGGER trg_support_ticket_updated_at
    BEFORE UPDATE ON support_ticket
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE faq_entry (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    faq_code                VARCHAR(60)  NOT NULL,
    category_code           VARCHAR(60)  NOT NULL,
    content_language_id     BIGINT       NOT NULL REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    question_text           VARCHAR(400) NOT NULL,
    answer_text             TEXT         NOT NULL,
    sort_order              INTEGER      NOT NULL DEFAULT 100,
    is_published            BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_faq_entry_code_lang UNIQUE (faq_code, content_language_id)
);

CREATE TRIGGER trg_faq_entry_updated_at
    BEFORE UPDATE ON faq_entry
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. referral_event (Links directly to Module 1 candidate_referral!)
-- ----------------------------------------------------------------------------
CREATE TABLE referral_event (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_referral_id   BIGINT       NOT NULL REFERENCES candidate_referral(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    event_code              VARCHAR(60)  NOT NULL,
    event_metadata          JSONB,
    occurred_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT
);
CREATE INDEX idx_referral_event_referral_time ON referral_event (candidate_referral_id, occurred_at DESC);

CREATE TRIGGER trg_referral_event_append_only
    BEFORE UPDATE OR DELETE ON referral_event
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();
