-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/03_administration/03_partitions_and_views.sql
-- Module: Administration (Phase 2)
-- Purpose: Monthly RANGE-partitioned append-only audit & system error logs,
--          Section 3 blocking helper function, and RBAC / discovery views.
-- Standards: Section 3, Section 5 (Rule Groups 1, 2, 4, 8, 10)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. audit_event_log (RANGE partitioned monthly on occurred_at, append-only)
--    Every sensitive action across all modules is recorded immutably here.
-- ----------------------------------------------------------------------------
CREATE TABLE audit_event_log (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY,
    actor_user_id       BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    audit_action_id     BIGINT       NOT NULL REFERENCES lookup_audit_action(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    entity_name         VARCHAR(80)  NOT NULL,
    entity_id           BIGINT,
    module_code         VARCHAR(40)  NOT NULL,
    old_values_json     JSONB,
    new_values_json     JSONB,
    ip_address          INET,
    user_agent          VARCHAR(400),
    correlation_id      VARCHAR(80),
    occurred_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_audit_event_log PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);

CREATE INDEX idx_audit_event_actor_time ON audit_event_log (actor_user_id, occurred_at DESC);
CREATE INDEX idx_audit_event_entity_time ON audit_event_log (entity_name, entity_id, occurred_at DESC);
CREATE INDEX idx_audit_event_action_time ON audit_event_log (audit_action_id, occurred_at DESC);

CREATE TRIGGER trg_audit_event_log_append_only
    BEFORE UPDATE OR DELETE ON audit_event_log
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE audit_event_log IS 'Immutable append-only monthly RANGE-partitioned audit trail for all sensitive actions.';

-- ----------------------------------------------------------------------------
-- 2. system_error_log (RANGE partitioned monthly on occurred_at, append-only)
-- ----------------------------------------------------------------------------
CREATE TABLE system_error_log (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY,
    error_severity_id   BIGINT       NOT NULL REFERENCES lookup_error_severity(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    module_code         VARCHAR(40)  NOT NULL,
    error_code          VARCHAR(60)  NOT NULL,
    error_message       VARCHAR(2000) NOT NULL,
    context_json        JSONB,
    correlation_id      VARCHAR(80),
    actor_user_id       BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    occurred_at         TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_system_error_log PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);

CREATE INDEX idx_system_error_severity_time ON system_error_log (error_severity_id, occurred_at DESC);
CREATE INDEX idx_system_error_module_time ON system_error_log (module_code, occurred_at DESC);

CREATE TRIGGER trg_system_error_log_append_only
    BEFORE UPDATE OR DELETE ON system_error_log
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE system_error_log IS 'Immutable append-only monthly RANGE-partitioned system error log.';

-- Create 8 monthly partitions (2026-11 through 2027-06) + default safety partitions
SELECT fn_create_monthly_partitions('audit_event_log', DATE '2026-11-01', 8);
CREATE TABLE part_audit_event_log_default
    PARTITION OF audit_event_log DEFAULT;

SELECT fn_create_monthly_partitions('system_error_log', DATE '2026-11-01', 8);
CREATE TABLE part_system_error_log_default
    PARTITION OF system_error_log DEFAULT;

-- ----------------------------------------------------------------------------
-- 3. Section 3 Access Helper: fn_is_candidate_blocked()
--    Returns TRUE if candidate has actively blocked viewer user or viewer org.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_is_candidate_blocked(
    p_candidate_profile_id  BIGINT,
    p_viewer_user_id        BIGINT,
    p_viewer_org_id         BIGINT DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM blocking_entry be
        WHERE be.is_active = TRUE
          AND be.blocker_candidate_id = p_candidate_profile_id
          AND (
              (p_viewer_user_id IS NOT NULL AND be.blocked_user_id = p_viewer_user_id)
              OR (p_viewer_org_id IS NOT NULL AND be.blocked_organisation_id = p_viewer_org_id)
          )
    );
$$;

-- ----------------------------------------------------------------------------
-- 4. Read Views (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_active_user_roles_permissions AS
SELECT
    u.id AS app_user_id,
    u.account_email,
    r.code AS role_code,
    p.module_code,
    p.code AS permission_code,
    ur.assigned_at,
    ur.expires_at
FROM app_user u
JOIN user_role ur ON ur.app_user_id = u.id
    AND ur.is_active = TRUE
    AND (ur.expires_at IS NULL OR ur.expires_at > NOW())
JOIN app_role r ON r.id = ur.app_role_id AND r.is_active = TRUE
JOIN role_permission rp ON rp.app_role_id = r.id
JOIN permission p ON p.id = rp.permission_id AND p.is_active = TRUE
WHERE u.deleted_at IS NULL
  AND u.is_active = TRUE;

CREATE OR REPLACE VIEW vw_discoverable_candidates AS
SELECT
    cp.id AS candidate_profile_id,
    cp.public_slug,
    cp.first_name,
    cp.last_name,
    cp.headline,
    cp.primary_city_id,
    cp.total_experience_months,
    cp.is_open_to_work,
    cp.updated_at
FROM candidate_profile cp
WHERE cp.deleted_at IS NULL
  AND cp.is_discoverable = TRUE;
