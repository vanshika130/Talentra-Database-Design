-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/06_licences_devices_sessions/02_tables.sql
-- Module: Licences, Seats, Devices and Sessions (Phase 3)
-- Scope: Subscription licences (explicit max_users > 0 & max_devices_per_user > 0),
--        seat allocation, registered user devices, upgraded user_session links,
--        and append-only revocation events.
-- Standards: Section 5 (Rule Groups 1, 2, 4, 6, 9) - Backlog B36, B39, B42, B45
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. licence (Explicit max_users & max_devices_per_user > 0 per Rule Group 9)
-- ----------------------------------------------------------------------------
CREATE TABLE licence (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id              BIGINT       NOT NULL REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    licence_code            VARCHAR(50)  NOT NULL,
    licence_status_id       BIGINT       NOT NULL REFERENCES lookup_licence_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    max_users               INTEGER      NOT NULL,
    max_devices_per_user    INTEGER      NOT NULL,
    starts_at               TIMESTAMPTZ  NOT NULL,
    ends_at                 TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_licence_code UNIQUE (licence_code),
    CONSTRAINT chk_licence_max_users CHECK (max_users > 0),
    CONSTRAINT chk_licence_max_devices CHECK (max_devices_per_user > 0),
    CONSTRAINT chk_licence_dates CHECK (ends_at IS NULL OR ends_at > starts_at)
);
CREATE INDEX idx_licence_account_status ON licence (account_id, licence_status_id);

CREATE TRIGGER trg_licence_updated_at
    BEFORE UPDATE ON licence
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE licence IS 'Commercial licence enforcing positive max_users and max_devices_per_user (Section 5 Rule Group 9).';

-- ----------------------------------------------------------------------------
-- 2. licence_seat (Allocated seats per user under a licence)
-- ----------------------------------------------------------------------------
CREATE TABLE licence_seat (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    licence_id          BIGINT       NOT NULL REFERENCES licence(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    app_user_id         BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    seat_status_id      BIGINT       NOT NULL REFERENCES lookup_seat_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assigned_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    released_at         TIMESTAMPTZ,
    is_active           BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_licence_seat_dates CHECK (released_at IS NULL OR released_at >= assigned_at)
);
CREATE UNIQUE INDEX idx_licence_seat_active_user_licence
    ON licence_seat (licence_id, app_user_id)
    WHERE is_active = TRUE;
CREATE INDEX idx_licence_seat_user_id ON licence_seat (app_user_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_licence_seat_updated_at
    BEFORE UPDATE ON licence_seat
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 3. user_device (Registered devices per user)
-- ----------------------------------------------------------------------------
CREATE TABLE user_device (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id         BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    device_type_id      BIGINT       NOT NULL REFERENCES lookup_device_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    device_fingerprint  VARCHAR(150) NOT NULL,
    device_label        VARCHAR(120),
    os_name             VARCHAR(60),
    browser_name        VARCHAR(60),
    is_trusted          BOOLEAN      NOT NULL DEFAULT FALSE,
    is_active           BOOLEAN      NOT NULL DEFAULT TRUE,
    last_seen_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    revoked_at          TIMESTAMPTZ,
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_device_user_fingerprint UNIQUE (app_user_id, device_fingerprint)
);
CREATE INDEX idx_user_device_active_user ON user_device (app_user_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_user_device_updated_at
    BEFORE UPDATE ON user_device
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN user_device.device_fingerprint IS '[Personal] Stable device fingerprint token registered per user.';

-- ----------------------------------------------------------------------------
-- 4. Upgrade user_session (Module 3) to connect directly to licence & device
-- ----------------------------------------------------------------------------
ALTER TABLE user_session
    ADD COLUMN licence_id        BIGINT REFERENCES licence(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN user_device_id    BIGINT REFERENCES user_device(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN session_status_id BIGINT REFERENCES lookup_session_status(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_user_session_licence_user_active
    ON user_session (licence_id, app_user_id, expires_at)
    WHERE ended_at IS NULL;
CREATE INDEX idx_user_session_device_id ON user_session (user_device_id) WHERE ended_at IS NULL;

-- ----------------------------------------------------------------------------
-- 5. device_session_revocation_event (Append-only revocation audit per Rule 9)
-- ----------------------------------------------------------------------------
CREATE TABLE device_session_revocation_event (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id         BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    user_device_id      BIGINT       REFERENCES user_device(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    user_session_id     BIGINT       REFERENCES user_session(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revoked_by_user_id  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    reason_text         VARCHAR(300) NOT NULL,
    revoked_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_revocation_target_present CHECK (user_device_id IS NOT NULL OR user_session_id IS NOT NULL)
);
CREATE INDEX idx_revocation_event_user_time ON device_session_revocation_event (app_user_id, revoked_at DESC);

CREATE TRIGGER trg_device_session_revocation_append_only
    BEFORE UPDATE OR DELETE ON device_session_revocation_event
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();
