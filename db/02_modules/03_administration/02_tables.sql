-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/03_administration/02_tables.sql
-- Module: Administration (Phase 2) + Cross-Module FK Integration
-- Scope: Upgrades app_user anchor, connects Module 1 -> Module 2 soft ref
--        (candidate_shortlist_history.job_requirement_ref -> job_requirement),
--        and creates RBAC (roles, permissions), credentials, identity
--        verification boundary, sessions, consent records, and blocking lists.
-- Standards: Section 3 (Actors & Rules), Section 5 (Rule Groups 1-7), Section 6
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 0. Cross-Module Integration Upgrades
--    (a) Enrich app_user anchor stub with status, language & self-ref audit FKs
--    (b) Attach formal FK from Profile shortlist history -> Jobs requirement
-- ----------------------------------------------------------------------------
ALTER TABLE app_user
    ADD COLUMN user_status_id      BIGINT REFERENCES lookup_user_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN primary_language_id BIGINT REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN last_login_at       TIMESTAMPTZ,
    ADD CONSTRAINT fk_app_user_created_by FOREIGN KEY (created_by) REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD CONSTRAINT fk_app_user_updated_by FOREIGN KEY (updated_by) REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_app_user_status_id ON app_user (user_status_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_app_user_primary_language_id ON app_user (primary_language_id) WHERE deleted_at IS NULL;

-- Connect Module 1 (Profile) -> Module 2 (Jobs and Applications)
ALTER TABLE candidate_shortlist_history
    ADD CONSTRAINT fk_candidate_shortlist_job_req
    FOREIGN KEY (job_requirement_ref) REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_candidate_shortlist_job_req ON candidate_shortlist_history (job_requirement_ref)
    WHERE job_requirement_ref IS NOT NULL;

COMMENT ON COLUMN candidate_shortlist_history.job_requirement_ref IS '[Internal] Enforced FK to job_requirement(id) attached in Administration integration pass.';

-- ----------------------------------------------------------------------------
-- 1. app_role (Avoids reserved keyword "role"; all 9 Docket actors seeded)
-- ----------------------------------------------------------------------------
CREATE TABLE app_role (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    description_text VARCHAR(500),
    is_system_role  BOOLEAN      NOT NULL DEFAULT TRUE,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_app_role_code UNIQUE (code)
);

CREATE TRIGGER trg_app_role_updated_at
    BEFORE UPDATE ON app_role
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 2. permission (Fine-grained RBAC capabilities)
-- ----------------------------------------------------------------------------
CREATE TABLE permission (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(80)  NOT NULL,
    module_code     VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    description_text VARCHAR(500),
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_permission_code UNIQUE (code)
);
CREATE INDEX idx_permission_module_code ON permission (module_code);

CREATE TRIGGER trg_permission_updated_at
    BEFORE UPDATE ON permission
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 3. role_permission (RBAC mapping matrix)
-- ----------------------------------------------------------------------------
CREATE TABLE role_permission (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_role_id     BIGINT       NOT NULL REFERENCES app_role(id) ON UPDATE CASCADE ON DELETE CASCADE,
    permission_id   BIGINT       NOT NULL REFERENCES permission(id) ON UPDATE CASCADE ON DELETE CASCADE,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_role_permission UNIQUE (app_role_id, permission_id)
);
CREATE INDEX idx_role_permission_permission_id ON role_permission (permission_id);

-- ----------------------------------------------------------------------------
-- 4. user_role (User-to-role assignment with optional expiry)
-- ----------------------------------------------------------------------------
CREATE TABLE user_role (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id     BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    app_role_id     BIGINT       NOT NULL REFERENCES app_role(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assigned_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    expires_at      TIMESTAMPTZ,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_role UNIQUE (app_user_id, app_role_id),
    CONSTRAINT chk_user_role_dates CHECK (expires_at IS NULL OR expires_at > assigned_at)
);
CREATE INDEX idx_user_role_role_id ON user_role (app_role_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_user_role_updated_at
    BEFORE UPDATE ON user_role
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. user_credential (Hashed credentials - STRICTLY SENSITIVE)
-- ----------------------------------------------------------------------------
CREATE TABLE user_credential (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    credential_type_id      BIGINT       NOT NULL REFERENCES lookup_credential_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    secret_hash             VARCHAR(512) NOT NULL,
    hash_algorithm          VARCHAR(40)  NOT NULL DEFAULT 'argon2id',
    mfa_enabled             BOOLEAN      NOT NULL DEFAULT FALSE,
    mfa_secret_ref          VARCHAR(255),
    failed_attempt_count    SMALLINT     NOT NULL DEFAULT 0,
    locked_until_at         TIMESTAMPTZ,
    password_changed_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_credential_user_type UNIQUE (app_user_id, credential_type_id),
    CONSTRAINT chk_user_credential_failed_attempts CHECK (failed_attempt_count >= 0)
);

CREATE TRIGGER trg_user_credential_updated_at
    BEFORE UPDATE ON user_credential
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN user_credential.secret_hash IS '[Sensitive] Password/token hash only (argon2id/bcrypt). Never store plaintext secrets.';
COMMENT ON COLUMN user_credential.mfa_secret_ref IS '[Sensitive] Vault/KMS encrypted reference for MFA secret.';

-- ----------------------------------------------------------------------------
-- 6. user_identity_verification (Section 6 External Boundary: outcome & token)
-- ----------------------------------------------------------------------------
CREATE TABLE user_identity_verification (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    verification_status_id  BIGINT       NOT NULL REFERENCES lookup_identity_verification_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    provider_code           VARCHAR(60)  NOT NULL,
    external_token_ref      VARCHAR(200) NOT NULL,
    idempotency_key         VARCHAR(100) NOT NULL,
    verified_at             TIMESTAMPTZ,
    expires_at              TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_id_verification_token UNIQUE (provider_code, external_token_ref),
    CONSTRAINT uq_id_verification_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_id_verification_times CHECK (expires_at IS NULL OR verified_at IS NULL OR expires_at > verified_at)
);
CREATE INDEX idx_id_verification_user_id ON user_identity_verification (app_user_id);

CREATE TRIGGER trg_user_identity_verification_updated_at
    BEFORE UPDATE ON user_identity_verification
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN user_identity_verification.external_token_ref IS '[Sensitive] External verification token only. Raw national IDs are never stored in clear text.';

-- ----------------------------------------------------------------------------
-- 7. user_session (Identity session tracking; device limits expanded in Phase 3)
-- ----------------------------------------------------------------------------
CREATE TABLE user_session (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    session_token_hash      CHAR(64)     NOT NULL,
    device_identifier       VARCHAR(150) NOT NULL,
    ip_address              INET,
    user_agent              VARCHAR(400),
    started_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_activity_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    expires_at              TIMESTAMPTZ  NOT NULL,
    ended_at                TIMESTAMPTZ,
    revoked_by_user_id      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revoke_reason           VARCHAR(200),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_user_session_token_hash UNIQUE (session_token_hash),
    CONSTRAINT chk_user_session_times CHECK (
        expires_at > started_at AND
        last_activity_at >= started_at AND
        (ended_at IS NULL OR ended_at >= started_at)
    )
);
CREATE INDEX idx_user_session_active_user ON user_session (app_user_id, expires_at) WHERE ended_at IS NULL;

CREATE TRIGGER trg_user_session_updated_at
    BEFORE UPDATE ON user_session
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN user_session.session_token_hash IS '[Sensitive] SHA-256 hash of session bearer token.';
COMMENT ON COLUMN user_session.ip_address IS '[Personal] Client IP stored as native INET.';

-- ----------------------------------------------------------------------------
-- 8. user_consent_record (Privacy/GDPR consent lifecycle)
-- ----------------------------------------------------------------------------
CREATE TABLE user_consent_record (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    consent_type_id         BIGINT       NOT NULL REFERENCES lookup_consent_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    policy_version          VARCHAR(30)  NOT NULL,
    is_granted              BOOLEAN      NOT NULL,
    granted_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    revoked_at              TIMESTAMPTZ,
    source_ip               INET,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_user_consent_revoked CHECK (revoked_at IS NULL OR revoked_at >= granted_at)
);
CREATE INDEX idx_user_consent_user_type ON user_consent_record (app_user_id, consent_type_id, granted_at DESC);

CREATE TRIGGER trg_user_consent_record_updated_at
    BEFORE UPDATE ON user_consent_record
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 9. blocking_entry (Section 3 Rule: blocked party cannot see candidate)
-- ----------------------------------------------------------------------------
CREATE TABLE blocking_entry (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    blocker_user_id             BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    blocker_candidate_id        BIGINT       REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    target_type_id              BIGINT       NOT NULL REFERENCES lookup_block_target_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    blocked_user_id             BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE CASCADE,
    blocked_organisation_id     BIGINT       REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE CASCADE,
    blocked_candidate_id        BIGINT       REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    reason_text                 VARCHAR(500),
    is_active                   BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_blocking_exactly_one_target CHECK (
        ((blocked_user_id IS NOT NULL)::INT +
         (blocked_organisation_id IS NOT NULL)::INT +
         (blocked_candidate_id IS NOT NULL)::INT) = 1
    ),
    CONSTRAINT chk_blocking_no_self_user CHECK (blocked_user_id IS NULL OR blocked_user_id <> blocker_user_id),
    CONSTRAINT chk_blocking_no_self_candidate CHECK (
        blocker_candidate_id IS NULL OR blocked_candidate_id IS NULL OR blocked_candidate_id <> blocker_candidate_id
    )
);

CREATE INDEX idx_blocking_blocker_user ON blocking_entry (blocker_user_id) WHERE is_active = TRUE;
CREATE INDEX idx_blocking_blocker_candidate ON blocking_entry (blocker_candidate_id) WHERE is_active = TRUE AND blocker_candidate_id IS NOT NULL;
CREATE INDEX idx_blocking_blocked_user ON blocking_entry (blocked_user_id) WHERE is_active = TRUE AND blocked_user_id IS NOT NULL;
CREATE INDEX idx_blocking_blocked_org ON blocking_entry (blocked_organisation_id) WHERE is_active = TRUE AND blocked_organisation_id IS NOT NULL;

CREATE TRIGGER trg_blocking_entry_updated_at
    BEFORE UPDATE ON blocking_entry
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE blocking_entry IS 'Cross-actor blocking table enforcing Section 3 visibility rule between candidates, employers, recruiters, and consultants.';

-- ----------------------------------------------------------------------------
-- Seed All 9 Docket Actors & Core Permissions
-- ----------------------------------------------------------------------------
INSERT INTO app_role (code, name_label_key, description_text, sort_order) VALUES
    ('super_admin', 'role.super_admin', 'Platform super administrator with full governance access', 1),
    ('admin', 'role.admin', 'Platform operations administrator', 2),
    ('account_admin', 'role.account_admin', 'Organisation account administrator', 3),
    ('guest', 'role.guest', 'Unauthenticated or browse-only visitor', 4),
    ('candidate', 'role.candidate', 'Job seeker managing profile and applications', 5),
    ('employer', 'role.employer', 'Employer posting jobs and reviewing applicants', 6),
    ('recruiter', 'role.recruiter', 'Recruiter scoped to assigned company requirements', 7),
    ('consultant', 'role.consultant', 'Freelance consultant acting only on consultant-open jobs', 8),
    ('placement_officer', 'role.placement_officer', 'Campus placement officer (TPO)', 9);

INSERT INTO permission (code, module_code, name_label_key, description_text) VALUES
    ('profile.read_self', 'profile', 'perm.profile.read_self', 'Read own candidate profile'),
    ('profile.write_self', 'profile', 'perm.profile.write_self', 'Edit own candidate profile and resumes'),
    ('profile.search', 'profile', 'perm.profile.search', 'Search discoverable candidate profiles'),
    ('job.create', 'jobs', 'perm.job.create', 'Create and publish job requirements'),
    ('job.read_company', 'jobs', 'perm.job.read_company', 'Read job requirements scoped to own company'),
    ('job.read_consultant_open', 'jobs', 'perm.job.read_consultant_open', 'View jobs open to consultants'),
    ('application.create', 'jobs', 'perm.application.create', 'Submit job application'),
    ('application.manage_pipeline', 'jobs', 'perm.application.manage_pipeline', 'Shortlist, interview, offer, reject applications'),
    ('admin.manage_roles', 'administration', 'perm.admin.manage_roles', 'Assign or revoke user roles and permissions'),
    ('admin.read_audit_log', 'administration', 'perm.admin.read_audit_log', 'Read append-only audit trail'),
    ('admin.manage_blocks', 'administration', 'perm.admin.manage_blocks', 'Create or remove blocking entries');

-- Seed baseline RBAC matrix
INSERT INTO role_permission (app_role_id, permission_id)
SELECT r.id, p.id FROM app_role r CROSS JOIN permission p
WHERE r.code = 'super_admin';

INSERT INTO role_permission (app_role_id, permission_id)
SELECT r.id, p.id FROM app_role r JOIN permission p ON p.code IN (
    'profile.read_self', 'profile.write_self', 'application.create', 'admin.manage_blocks'
)
WHERE r.code = 'candidate';

INSERT INTO role_permission (app_role_id, permission_id)
SELECT r.id, p.id FROM app_role r JOIN permission p ON p.code IN (
    'profile.search', 'job.create', 'job.read_company', 'application.manage_pipeline', 'admin.manage_blocks'
)
WHERE r.code IN ('employer', 'account_admin');

INSERT INTO role_permission (app_role_id, permission_id)
SELECT r.id, p.id FROM app_role r JOIN permission p ON p.code IN (
    'profile.search', 'job.read_company', 'application.manage_pipeline', 'admin.manage_blocks'
)
WHERE r.code = 'recruiter';

INSERT INTO role_permission (app_role_id, permission_id)
SELECT r.id, p.id FROM app_role r JOIN permission p ON p.code IN (
    'profile.search', 'job.read_consultant_open', 'admin.manage_blocks'
)
WHERE r.code = 'consultant';
