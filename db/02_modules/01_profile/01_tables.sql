-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: 02_profile_module.sql
-- Module: Profile (Common Module - Phase 1)
-- Scope: Candidate identity & contact, address, education, work experience,
--        skills, languages, resume templates & versions, projects,
--        assessments & scores, course enrolments, profile completion scoring,
--        shortlist/bookmark history (append-only), and referral tracking.
--        (High-volume partitioned tables live in 03_profile_partitions.sql.)
-- Standards: Section 5 (Rule Groups 1-7)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. candidate_profile (Core aggregate root - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_profile (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    app_user_id                 BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    public_slug                 VARCHAR(80)  NOT NULL,
    first_name                  VARCHAR(150) NOT NULL,
    last_name                   VARCHAR(150),
    headline                    VARCHAR(240),
    summary_text                TEXT,
    content_language_id         BIGINT       REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    date_of_birth               DATE,
    gender_id                   BIGINT       REFERENCES lookup_gender(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    primary_city_id             BIGINT       REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    total_experience_months     SMALLINT     NOT NULL DEFAULT 0,
    notice_period_id            BIGINT       REFERENCES lookup_notice_period(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    current_annual_salary       NUMERIC(14,2),
    current_currency_code       CHAR(3),
    expected_min_salary         NUMERIC(14,2),
    expected_max_salary         NUMERIC(14,2),
    expected_currency_code      CHAR(3),
    is_open_to_work             BOOLEAN      NOT NULL DEFAULT TRUE,
    is_discoverable             BOOLEAN      NOT NULL DEFAULT TRUE,
    source_legacy_ref           VARCHAR(100),
    created_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at                  TIMESTAMPTZ,
    CONSTRAINT uq_candidate_profile_app_user_id UNIQUE (app_user_id),
    CONSTRAINT uq_candidate_profile_public_slug UNIQUE (public_slug),
    CONSTRAINT uq_candidate_profile_source_legacy_ref UNIQUE (source_legacy_ref),
    CONSTRAINT chk_candidate_profile_exp_months CHECK (total_experience_months >= 0 AND total_experience_months <= 720),
    CONSTRAINT chk_candidate_profile_dob CHECK (date_of_birth IS NULL OR date_of_birth >= DATE '1920-01-01'),
    CONSTRAINT chk_candidate_profile_curr_salary_pair CHECK (
        (current_annual_salary IS NULL AND current_currency_code IS NULL) OR
        (current_annual_salary IS NOT NULL AND current_currency_code IS NOT NULL AND current_annual_salary >= 0)
    ),
    CONSTRAINT chk_candidate_profile_exp_salary_pair CHECK (
        (expected_min_salary IS NULL AND expected_max_salary IS NULL AND expected_currency_code IS NULL) OR
        (expected_currency_code IS NOT NULL AND
         (expected_min_salary IS NULL OR expected_min_salary >= 0) AND
         (expected_max_salary IS NULL OR expected_max_salary >= 0) AND
         (expected_min_salary IS NULL OR expected_max_salary IS NULL OR expected_min_salary <= expected_max_salary))
    ),
    CONSTRAINT chk_candidate_profile_curr_ccy_upper CHECK (current_currency_code IS NULL OR current_currency_code = UPPER(current_currency_code)),
    CONSTRAINT chk_candidate_profile_exp_ccy_upper CHECK (expected_currency_code IS NULL OR expected_currency_code = UPPER(expected_currency_code))
);

CREATE INDEX idx_candidate_profile_primary_city_id ON candidate_profile (primary_city_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_profile_open_exp ON candidate_profile (is_open_to_work, total_experience_months) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_profile_notice_period_id ON candidate_profile (notice_period_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_candidate_profile_updated_at
    BEFORE UPDATE ON candidate_profile
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE candidate_profile IS 'Core candidate profile aggregate root (soft-deleted via deleted_at).';
COMMENT ON COLUMN candidate_profile.first_name IS '[Personal] UTF-8 person name up to 150 chars; no script assumptions.';
COMMENT ON COLUMN candidate_profile.last_name IS '[Personal] Nullable for mononyms; UTF-8 up to 150 chars.';
COMMENT ON COLUMN candidate_profile.summary_text IS '[Personal] Unbounded TEXT justified for free-form candidate bio/summary.';
COMMENT ON COLUMN candidate_profile.date_of_birth IS '[Personal] Nullable when candidate chooses not to disclose.';
COMMENT ON COLUMN candidate_profile.current_annual_salary IS '[Sensitive] Fixed-precision decimal; NULL means undisclosed (not 0).';
COMMENT ON COLUMN candidate_profile.expected_min_salary IS '[Sensitive] Fixed-precision decimal paired with expected_currency_code.';
COMMENT ON COLUMN candidate_profile.source_legacy_ref IS '[Internal] Natural key for migration/sync with legacy Northbridge systems.';

-- ----------------------------------------------------------------------------
-- 2. candidate_contact (Multiple verified emails/phones - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_contact (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    contact_channel_id      BIGINT       NOT NULL REFERENCES lookup_contact_channel(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    country_id              BIGINT       REFERENCES country(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    contact_value           VARCHAR(254) NOT NULL,
    is_primary              BOOLEAN      NOT NULL DEFAULT FALSE,
    is_verified             BOOLEAN      NOT NULL DEFAULT FALSE,
    verified_at             TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT uq_candidate_contact_value UNIQUE (contact_channel_id, contact_value),
    CONSTRAINT chk_candidate_contact_verified_pair CHECK (
        (is_verified = FALSE AND verified_at IS NULL) OR (is_verified = TRUE AND verified_at IS NOT NULL)
    )
);

CREATE INDEX idx_candidate_contact_candidate_profile_id ON candidate_contact (candidate_profile_id) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX idx_candidate_contact_primary_per_channel
    ON candidate_contact (candidate_profile_id, contact_channel_id)
    WHERE is_primary = TRUE AND deleted_at IS NULL;

CREATE TRIGGER trg_candidate_contact_updated_at
    BEFORE UPDATE ON candidate_contact
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN candidate_contact.contact_value IS '[Personal] Email stored lowercase <=254 chars; phone stored in E.164 format with country_id.';

-- ----------------------------------------------------------------------------
-- 3. candidate_address (Location & optional coordinates - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_address (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    country_id              BIGINT       NOT NULL REFERENCES country(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    state_id                BIGINT       REFERENCES state(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    city_id                 BIGINT       REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    address_line_1          VARCHAR(200),
    address_line_2          VARCHAR(200),
    postal_code             VARCHAR(20),
    latitude                NUMERIC(9,6),
    longitude               NUMERIC(9,6),
    coord_source            VARCHAR(50),
    is_current              BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT chk_candidate_address_lat CHECK (latitude IS NULL OR (latitude >= -90 AND latitude <= 90)),
    CONSTRAINT chk_candidate_address_lon CHECK (longitude IS NULL OR (longitude >= -180 AND longitude <= 180))
);

CREATE INDEX idx_candidate_address_candidate_profile_id ON candidate_address (candidate_profile_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_address_city_id ON candidate_address (city_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_candidate_address_updated_at
    BEFORE UPDATE ON candidate_address
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN candidate_address.address_line_1 IS '[Personal] Street address; nullable when only city-level location is provided.';
COMMENT ON COLUMN candidate_address.latitude IS '[Personal] Optional WGS84 latitude with precision NUMERIC(9,6).';

-- ----------------------------------------------------------------------------
-- 4. candidate_education (Soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_education (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    qualification_id        BIGINT       NOT NULL REFERENCES qualification(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    institution_name        VARCHAR(200) NOT NULL,
    field_of_study          VARCHAR(150),
    start_date              DATE,
    end_date                DATE,
    is_ongoing              BOOLEAN      NOT NULL DEFAULT FALSE,
    grade_value             NUMERIC(6,2),
    grade_scale             VARCHAR(20),
    description_text        VARCHAR(1000),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT chk_candidate_education_dates CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date),
    CONSTRAINT chk_candidate_education_ongoing CHECK (is_ongoing = FALSE OR end_date IS NULL),
    CONSTRAINT chk_candidate_education_grade CHECK (grade_value IS NULL OR grade_value >= 0)
);

CREATE INDEX idx_candidate_education_candidate_profile_id ON candidate_education (candidate_profile_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_education_qualification_id ON candidate_education (qualification_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_candidate_education_updated_at
    BEFORE UPDATE ON candidate_education
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN candidate_education.institution_name IS '[Public] School/university name.';
COMMENT ON COLUMN candidate_education.grade_value IS '[Personal] GPA/percentage stored as fixed-precision decimal; NULL if undisclosed.';

-- ----------------------------------------------------------------------------
-- 5. candidate_work_experience (Soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_work_experience (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    organisation_id         BIGINT       REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE SET NULL,
    company_name_text       VARCHAR(200) NOT NULL,
    job_role_id             BIGINT       REFERENCES job_role(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    title_text              VARCHAR(150) NOT NULL,
    employment_type_id      BIGINT       REFERENCES employment_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    work_type_id            BIGINT       REFERENCES work_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    industry_id             BIGINT       REFERENCES industry(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    city_id                 BIGINT       REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    start_date              DATE         NOT NULL,
    end_date                DATE,
    is_current              BOOLEAN      NOT NULL DEFAULT FALSE,
    description_text        TEXT,
    content_language_id     BIGINT       REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT chk_candidate_work_exp_dates CHECK (end_date IS NULL OR end_date >= start_date),
    CONSTRAINT chk_candidate_work_exp_current CHECK (is_current = FALSE OR end_date IS NULL)
);

CREATE INDEX idx_candidate_work_exp_candidate_profile_id ON candidate_work_experience (candidate_profile_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_work_exp_job_role_id ON candidate_work_experience (job_role_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_work_exp_organisation_id ON candidate_work_experience (organisation_id) WHERE organisation_id IS NOT NULL AND deleted_at IS NULL;

CREATE TRIGGER trg_candidate_work_exp_updated_at
    BEFORE UPDATE ON candidate_work_experience
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN candidate_work_experience.organisation_id IS '[Internal] Nullable when employer is not registered on Talentra.';
COMMENT ON COLUMN candidate_work_experience.description_text IS '[Personal] Unbounded TEXT justified for role achievements/responsibilities.';

-- ----------------------------------------------------------------------------
-- 6. candidate_skill (Hard-delete join entity with attributes)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_skill (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    skill_id                BIGINT       NOT NULL REFERENCES skill(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    proficiency_level_id    BIGINT       NOT NULL REFERENCES lookup_proficiency_level(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    years_experience        NUMERIC(4,1),
    last_used_year          SMALLINT,
    is_primary              BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_candidate_skill_profile_skill UNIQUE (candidate_profile_id, skill_id),
    CONSTRAINT chk_candidate_skill_years CHECK (years_experience IS NULL OR (years_experience >= 0 AND years_experience <= 60)),
    CONSTRAINT chk_candidate_skill_last_used CHECK (last_used_year IS NULL OR last_used_year BETWEEN 1970 AND 2100)
);

CREATE INDEX idx_candidate_skill_skill_id ON candidate_skill (skill_id, proficiency_level_id);

CREATE TRIGGER trg_candidate_skill_updated_at
    BEFORE UPDATE ON candidate_skill
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 7. candidate_language (Hard-delete join entity)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_language (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    language_id             BIGINT       NOT NULL REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    reading_proficiency_id  BIGINT       REFERENCES lookup_proficiency_level(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    writing_proficiency_id  BIGINT       REFERENCES lookup_proficiency_level(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    speaking_proficiency_id BIGINT       REFERENCES lookup_proficiency_level(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_candidate_language_profile_lang UNIQUE (candidate_profile_id, language_id)
);

CREATE INDEX idx_candidate_language_language_id ON candidate_language (language_id);

CREATE TRIGGER trg_candidate_language_updated_at
    BEFORE UPDATE ON candidate_language
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 8. resume_template & candidate_resume_version (Tier 2 - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE resume_template (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code                    VARCHAR(60)  NOT NULL,
    name_label_key          VARCHAR(150) NOT NULL,
    template_version        INTEGER      NOT NULL DEFAULT 1,
    storage_uri             VARCHAR(500) NOT NULL,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_resume_template_code_version UNIQUE (code, template_version),
    CONSTRAINT chk_resume_template_version CHECK (template_version >= 1)
);

CREATE TABLE candidate_resume_version (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    resume_template_id      BIGINT       REFERENCES resume_template(id) ON UPDATE CASCADE ON DELETE SET NULL,
    version_number          INTEGER      NOT NULL,
    title_text              VARCHAR(150) NOT NULL,
    storage_uri             VARCHAR(500) NOT NULL,
    mime_type               VARCHAR(100) NOT NULL,
    file_size_bytes         BIGINT       NOT NULL,
    sha256_checksum         CHAR(64)     NOT NULL,
    content_language_id     BIGINT       REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    parsed_resume_text      TEXT,
    is_primary              BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT uq_candidate_resume_version_num UNIQUE (candidate_profile_id, version_number),
    CONSTRAINT chk_candidate_resume_version_num CHECK (version_number >= 1),
    CONSTRAINT chk_candidate_resume_size CHECK (file_size_bytes > 0)
);

CREATE INDEX idx_candidate_resume_profile_id ON candidate_resume_version (candidate_profile_id) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX idx_candidate_resume_primary_unique
    ON candidate_resume_version (candidate_profile_id)
    WHERE is_primary = TRUE AND deleted_at IS NULL;

CREATE TRIGGER trg_candidate_resume_version_updated_at
    BEFORE UPDATE ON candidate_resume_version
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN candidate_resume_version.parsed_resume_text IS '[Personal] Unbounded TEXT justified for full parsed resume body.';
COMMENT ON COLUMN candidate_resume_version.storage_uri IS '[Sensitive] Object storage pointer; signed access enforced at app layer.';

-- ----------------------------------------------------------------------------
-- 9. candidate_project (Tier 1: Profile projects - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_project (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    project_type_id         BIGINT       NOT NULL REFERENCES lookup_project_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    title_text              VARCHAR(200) NOT NULL,
    role_name               VARCHAR(120) NOT NULL,
    start_date              DATE,
    end_date                DATE,
    outcome_summary         VARCHAR(1000),
    project_url             VARCHAR(500),
    content_language_id     BIGINT       REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT chk_candidate_project_dates CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date)
);

CREATE INDEX idx_candidate_project_candidate_profile_id ON candidate_project (candidate_profile_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_candidate_project_type_id ON candidate_project (project_type_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_candidate_project_updated_at
    BEFORE UPDATE ON candidate_project
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 10. assessment & candidate_assessment_attempt (Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE assessment (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code                    VARCHAR(60)  NOT NULL,
    title_text              VARCHAR(200) NOT NULL,
    skill_id                BIGINT       REFERENCES skill(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    max_score               NUMERIC(6,2) NOT NULL,
    passing_score           NUMERIC(6,2) NOT NULL,
    duration_minutes        SMALLINT     NOT NULL,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_assessment_code UNIQUE (code),
    CONSTRAINT chk_assessment_scores CHECK (max_score > 0 AND passing_score >= 0 AND passing_score <= max_score),
    CONSTRAINT chk_assessment_duration CHECK (duration_minutes > 0)
);

CREATE TABLE candidate_assessment_attempt (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    assessment_id           BIGINT       NOT NULL REFERENCES assessment(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    assessment_status_id    BIGINT       NOT NULL REFERENCES lookup_assessment_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    started_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    submitted_at            TIMESTAMPTZ,
    raw_score               NUMERIC(6,2),
    percentage_score        NUMERIC(5,2),
    percentile_rank         NUMERIC(5,2),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_assessment_attempt_times CHECK (submitted_at IS NULL OR submitted_at >= started_at),
    CONSTRAINT chk_assessment_attempt_pct CHECK (percentage_score IS NULL OR percentage_score BETWEEN 0 AND 100),
    CONSTRAINT chk_assessment_attempt_pctl CHECK (percentile_rank IS NULL OR percentile_rank BETWEEN 0 AND 100)
);

CREATE INDEX idx_candidate_assessment_profile_id ON candidate_assessment_attempt (candidate_profile_id, assessment_id);
CREATE INDEX idx_candidate_assessment_status_id ON candidate_assessment_attempt (assessment_status_id);

CREATE TRIGGER trg_candidate_assessment_attempt_updated_at
    BEFORE UPDATE ON candidate_assessment_attempt
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 11. course & candidate_course_enrolment (Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE course (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code                    VARCHAR(60)  NOT NULL,
    title_text              VARCHAR(200) NOT NULL,
    provider_name           VARCHAR(150) NOT NULL,
    skill_id                BIGINT       REFERENCES skill(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    duration_hours          NUMERIC(6,2),
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_course_code UNIQUE (code),
    CONSTRAINT chk_course_duration CHECK (duration_hours IS NULL OR duration_hours > 0)
);

CREATE TABLE candidate_course_enrolment (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    course_id               BIGINT       NOT NULL REFERENCES course(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    enrolment_status_id     BIGINT       NOT NULL REFERENCES lookup_enrolment_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    enrolled_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    completed_at            TIMESTAMPTZ,
    progress_percentage     NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    certificate_ref         VARCHAR(150),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_candidate_course_enrolment UNIQUE (candidate_profile_id, course_id),
    CONSTRAINT chk_course_enrolment_dates CHECK (completed_at IS NULL OR completed_at >= enrolled_at),
    CONSTRAINT chk_course_enrolment_progress CHECK (progress_percentage BETWEEN 0 AND 100)
);

CREATE INDEX idx_candidate_course_enrolment_course_id ON candidate_course_enrolment (course_id);

CREATE TRIGGER trg_candidate_course_enrolment_updated_at
    BEFORE UPDATE ON candidate_course_enrolment
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 12. candidate_profile_completion (1:1 Derived Score Table - Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_profile_completion (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    total_score_pct         NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    basic_info_pct          NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    education_pct           NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    experience_pct          NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    skills_pct              NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    resume_pct              NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    calculated_at           TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_candidate_profile_completion UNIQUE (candidate_profile_id),
    CONSTRAINT chk_completion_total CHECK (total_score_pct BETWEEN 0 AND 100),
    CONSTRAINT chk_completion_basic CHECK (basic_info_pct BETWEEN 0 AND 100),
    CONSTRAINT chk_completion_edu CHECK (education_pct BETWEEN 0 AND 100),
    CONSTRAINT chk_completion_exp CHECK (experience_pct BETWEEN 0 AND 100),
    CONSTRAINT chk_completion_skills CHECK (skills_pct BETWEEN 0 AND 100),
    CONSTRAINT chk_completion_resume CHECK (resume_pct BETWEEN 0 AND 100)
);

CREATE TRIGGER trg_candidate_profile_completion_updated_at
    BEFORE UPDATE ON candidate_profile_completion
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 13. candidate_shortlist_history (Append-only - Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_shortlist_history (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    actor_user_id           BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    organisation_id         BIGINT       REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    shortlist_action_id     BIGINT       NOT NULL REFERENCES lookup_shortlist_action(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_requirement_ref     BIGINT,
    note_text               VARCHAR(500),
    occurred_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE INDEX idx_candidate_shortlist_profile_time ON candidate_shortlist_history (candidate_profile_id, occurred_at DESC);
CREATE INDEX idx_candidate_shortlist_actor_time ON candidate_shortlist_history (actor_user_id, occurred_at DESC);

CREATE TRIGGER trg_candidate_shortlist_history_append_only
    BEFORE UPDATE OR DELETE ON candidate_shortlist_history
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON COLUMN candidate_shortlist_history.job_requirement_ref IS '[Internal] Soft reference until Jobs and Applications module FK is attached in next phase.';

-- ----------------------------------------------------------------------------
-- 14. candidate_referral (Tier 2)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_referral (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    referrer_candidate_id   BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    referred_email          VARCHAR(254) NOT NULL,
    referred_candidate_id   BIGINT       REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE SET NULL,
    referral_code           VARCHAR(40)  NOT NULL,
    referral_status_id      BIGINT       NOT NULL REFERENCES lookup_referral_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    expires_at              TIMESTAMPTZ  NOT NULL,
    converted_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_candidate_referral_code UNIQUE (referral_code),
    CONSTRAINT chk_candidate_referral_email_lower CHECK (referred_email = LOWER(referred_email)),
    CONSTRAINT chk_candidate_referral_not_self CHECK (referred_candidate_id IS NULL OR referred_candidate_id <> referrer_candidate_id),
    CONSTRAINT chk_candidate_referral_expiry CHECK (expires_at > created_at)
);

CREATE INDEX idx_candidate_referral_referrer_id ON candidate_referral (referrer_candidate_id);
CREATE INDEX idx_candidate_referral_status_id ON candidate_referral (referral_status_id);

CREATE TRIGGER trg_candidate_referral_updated_at
    BEFORE UPDATE ON candidate_referral
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN candidate_referral.referred_email IS '[Personal] Stored lowercase <=254 chars.';
