-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/06_licences_devices_sessions/03_partitions_and_concurrency.sql
-- Module: Licences, Seats, Devices and Sessions (Phase 3)
-- Purpose: Monthly RANGE-partitioned login_attempt log, concurrent device-limit
--          enforcement function (transactional locking per B45), and read views.
-- Standards: Section 5 (Rule Groups 2, 4, 8, 9)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. login_attempt (RANGE partitioned monthly on attempted_at, append-only)
-- ----------------------------------------------------------------------------
CREATE TABLE login_attempt (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY,
    app_user_id         BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    attempted_email     VARCHAR(254),
    login_outcome_id    BIGINT       NOT NULL REFERENCES lookup_login_outcome(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    device_fingerprint  VARCHAR(150),
    ip_address          INET,
    user_agent          VARCHAR(400),
    attempted_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_login_attempt PRIMARY KEY (id, attempted_at)
) PARTITION BY RANGE (attempted_at);

CREATE INDEX idx_login_attempt_user_time ON login_attempt (app_user_id, attempted_at DESC);
CREATE INDEX idx_login_attempt_outcome_time ON login_attempt (login_outcome_id, attempted_at DESC);

CREATE TRIGGER trg_login_attempt_append_only
    BEFORE UPDATE OR DELETE ON login_attempt
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

SELECT fn_create_monthly_partitions('login_attempt', DATE '2026-11-01', 8);
CREATE TABLE part_login_attempt_default
    PARTITION OF login_attempt DEFAULT;

-- ----------------------------------------------------------------------------
-- 2. Concurrent Device-Limit Enforcement (Backlog B45 / Rule Group 9)
--    Uses SELECT ... FOR UPDATE on app_user to serialize concurrent logins
--    from the same user so active sessions can NEVER exceed max_devices_per_user.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_register_session_with_limit(
    p_app_user_id       BIGINT,
    p_licence_id        BIGINT,
    p_user_device_id    BIGINT,
    p_token_hash        CHAR(64),
    p_device_identifier VARCHAR(150),
    p_ip_address        INET,
    p_user_agent        VARCHAR(400),
    p_expires_at        TIMESTAMPTZ
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_max_devices       INTEGER;
    v_active_sessions   INTEGER;
    v_active_status_id  BIGINT;
    v_exceed_action_id  BIGINT;
    v_new_session_id    BIGINT;
BEGIN
    -- Serialize concurrent login attempts for this user
    PERFORM 1 FROM app_user WHERE id = p_app_user_id FOR UPDATE;

    SELECT l.max_devices_per_user
      INTO v_max_devices
    FROM licence l
    JOIN licence_seat ls ON ls.licence_id = l.id AND ls.app_user_id = p_app_user_id AND ls.is_active = TRUE
    WHERE l.id = p_licence_id
      AND l.starts_at <= NOW()
      AND (l.ends_at IS NULL OR l.ends_at > NOW());

    IF v_max_devices IS NULL THEN
        RAISE EXCEPTION 'No active licence seat found for user % under licence %.', p_app_user_id, p_licence_id
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    -- Expired or ended/revoked sessions are NOT counted against the limit (Rule Group 9)
    SELECT COUNT(*)
      INTO v_active_sessions
    FROM user_session us
    WHERE us.app_user_id = p_app_user_id
      AND us.licence_id = p_licence_id
      AND us.ended_at IS NULL
      AND us.expires_at > NOW();

    IF v_active_sessions >= v_max_devices THEN
        SELECT id INTO v_exceed_action_id FROM lookup_audit_action WHERE code = 'device_limit_exceeded';
        IF v_exceed_action_id IS NOT NULL THEN
            INSERT INTO audit_event_log (
                actor_user_id, audit_action_id, entity_name, entity_id,
                module_code, ip_address, user_agent, created_by, updated_by
            ) VALUES (
                p_app_user_id, v_exceed_action_id, 'licence', p_licence_id,
                'licences_devices_sessions', p_ip_address, p_user_agent, p_app_user_id, p_app_user_id
            );
        END IF;

        RAISE EXCEPTION 'Device session limit (%) exceeded for user % under licence %.',
            v_max_devices, p_app_user_id, p_licence_id
            USING ERRCODE = 'check_violation';
    END IF;

    SELECT id INTO v_active_status_id FROM lookup_session_status WHERE code = 'active';

    INSERT INTO user_session (
        app_user_id, licence_id, user_device_id, session_status_id,
        session_token_hash, device_identifier, ip_address, user_agent,
        expires_at, created_by, updated_by
    ) VALUES (
        p_app_user_id, p_licence_id, p_user_device_id, v_active_status_id,
        p_token_hash, p_device_identifier, p_ip_address, p_user_agent,
        p_expires_at, p_app_user_id, p_app_user_id
    )
    RETURNING id INTO v_new_session_id;

    RETURN v_new_session_id;
END;
$$;

-- ----------------------------------------------------------------------------
-- 3. Read Views (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_licence_seat_utilization AS
SELECT
    l.id AS licence_id,
    l.account_id,
    l.licence_code,
    lst.code AS licence_status_code,
    l.max_users,
    l.max_devices_per_user,
    COUNT(ls.id) FILTER (WHERE ls.is_active = TRUE) AS assigned_active_seats,
    (l.max_users - COUNT(ls.id) FILTER (WHERE ls.is_active = TRUE)) AS remaining_seats
FROM licence l
JOIN lookup_licence_status lst ON lst.id = l.licence_status_id
LEFT JOIN licence_seat ls ON ls.licence_id = l.id
GROUP BY l.id, lst.code;

CREATE OR REPLACE VIEW vw_active_user_device_sessions AS
SELECT
    us.id AS user_session_id,
    us.app_user_id,
    us.licence_id,
    ud.device_label,
    dt.code AS device_type_code,
    us.started_at,
    us.last_activity_at,
    us.expires_at
FROM user_session us
LEFT JOIN user_device ud ON ud.id = us.user_device_id
LEFT JOIN lookup_device_type dt ON dt.id = ud.device_type_id
WHERE us.ended_at IS NULL
  AND us.expires_at > NOW();
