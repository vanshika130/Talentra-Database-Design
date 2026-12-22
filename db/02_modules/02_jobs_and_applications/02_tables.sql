-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/02_jobs_and_applications/02_tables.sql
-- Module: Jobs and Applications (Common Module - Phase 1)
-- Scope: Job requirements, required skills/qualifications, questionnaires &
--        questions, applications, answers, shortlists, interviews, offers,
--        joins, rejections, and candidate saved jobs.
-- Standards: Section 5 (Rule Groups 1-7)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. job_requirement (Core aggregate root - soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE job_requirement (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    posted_by_user_id       BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_code                VARCHAR(40)  NOT NULL,
    title_text              VARCHAR(200) NOT NULL,
    description_text        TEXT         NOT NULL,
    content_language_id     BIGINT       REFERENCES language(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_category_id         BIGINT       NOT NULL REFERENCES lookup_job_category(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_role_id             BIGINT       REFERENCES job_role(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    employment_type_id      BIGINT       NOT NULL REFERENCES employment_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    work_type_id            BIGINT       NOT NULL REFERENCES work_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    industry_id             BIGINT       REFERENCES industry(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    city_id                 BIGINT       REFERENCES city(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_status_id           BIGINT       NOT NULL REFERENCES lookup_job_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    publish_state_id        BIGINT       NOT NULL REFERENCES lookup_publish_state(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    total_positions         INTEGER      NOT NULL DEFAULT 1,
    filled_positions        INTEGER      NOT NULL DEFAULT 0,
    min_experience_months   SMALLINT,
    max_experience_months   SMALLINT,
    min_salary              NUMERIC(14,2),
    max_salary              NUMERIC(14,2),
    currency_code           CHAR(3),
    is_open_to_consultants  BOOLEAN      NOT NULL DEFAULT FALSE,
    published_at            TIMESTAMPTZ,
    application_deadline_at TIMESTAMPTZ,
    source_legacy_ref       VARCHAR(100),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ,
    CONSTRAINT uq_job_requirement_org_code UNIQUE (organisation_id, job_code),
    CONSTRAINT uq_job_requirement_source_legacy_ref UNIQUE (source_legacy_ref),
    CONSTRAINT chk_job_requirement_positions CHECK (total_positions >= 1 AND filled_positions >= 0 AND filled_positions <= total_positions),
    CONSTRAINT chk_job_requirement_exp_range CHECK (
        (min_experience_months IS NULL OR min_experience_months >= 0) AND
        (max_experience_months IS NULL OR max_experience_months <= 720) AND
        (min_experience_months IS NULL OR max_experience_months IS NULL OR min_experience_months <= max_experience_months)
    ),
    CONSTRAINT chk_job_requirement_salary_range CHECK (
        (min_salary IS NULL AND max_salary IS NULL AND currency_code IS NULL) OR
        (currency_code IS NOT NULL AND currency_code = UPPER(currency_code) AND
         (min_salary IS NULL OR min_salary >= 0) AND
         (max_salary IS NULL OR max_salary >= 0) AND
         (min_salary IS NULL OR max_salary IS NULL OR min_salary <= max_salary))
    ),
    CONSTRAINT chk_job_requirement_deadline CHECK (
        application_deadline_at IS NULL OR published_at IS NULL OR application_deadline_at >= published_at
    )
);

CREATE INDEX idx_job_requirement_org_status ON job_requirement (organisation_id, job_status_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_job_requirement_publish_open ON job_requirement (publish_state_id, job_status_id, city_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_job_requirement_consultants ON job_requirement (is_open_to_consultants, job_status_id) WHERE is_open_to_consultants = TRUE AND deleted_at IS NULL;
CREATE INDEX idx_job_requirement_category_role ON job_requirement (job_category_id, job_role_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_job_requirement_updated_at
    BEFORE UPDATE ON job_requirement
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE job_requirement IS 'Core job requirement aggregate root (soft-deleted via deleted_at).';
COMMENT ON COLUMN job_requirement.description_text IS '[Public] Unbounded TEXT justified for full job description content.';
COMMENT ON COLUMN job_requirement.min_salary IS '[Internal] Fixed-precision decimal paired with currency_code; NULL means undisclosed.';
COMMENT ON COLUMN job_requirement.is_open_to_consultants IS '[Internal] Enforces consultant access rule (Section 3): consultants only act on open requirements.';
COMMENT ON COLUMN job_requirement.source_legacy_ref IS '[Internal] Natural key for migration/sync with legacy Northbridge systems.';

-- ----------------------------------------------------------------------------
-- 2. job_requirement_skill & job_requirement_qualification
-- ----------------------------------------------------------------------------
CREATE TABLE job_requirement_skill (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_requirement_id      BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE CASCADE,
    skill_id                BIGINT       NOT NULL REFERENCES skill(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    min_proficiency_id      BIGINT       REFERENCES lookup_proficiency_level(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    min_years_experience    NUMERIC(4,1),
    is_mandatory            BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_job_requirement_skill UNIQUE (job_requirement_id, skill_id),
    CONSTRAINT chk_job_req_skill_years CHECK (min_years_experience IS NULL OR (min_years_experience >= 0 AND min_years_experience <= 60))
);
CREATE INDEX idx_job_requirement_skill_skill_id ON job_requirement_skill (skill_id);

CREATE TRIGGER trg_job_requirement_skill_updated_at
    BEFORE UPDATE ON job_requirement_skill
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE job_requirement_qualification (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_requirement_id      BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE CASCADE,
    qualification_id        BIGINT       NOT NULL REFERENCES qualification(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    is_mandatory            BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_job_requirement_qualification UNIQUE (job_requirement_id, qualification_id)
);
CREATE INDEX idx_job_requirement_qual_id ON job_requirement_qualification (qualification_id);

CREATE TRIGGER trg_job_requirement_qualification_updated_at
    BEFORE UPDATE ON job_requirement_qualification
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 3. job_questionnaire & job_questionnaire_question (Soft-delete)
-- ----------------------------------------------------------------------------
CREATE TABLE job_questionnaire (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_requirement_id      BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE CASCADE,
    title_text              VARCHAR(150) NOT NULL,
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at              TIMESTAMPTZ
);
CREATE INDEX idx_job_questionnaire_job_id ON job_questionnaire (job_requirement_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_job_questionnaire_updated_at
    BEFORE UPDATE ON job_questionnaire
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE job_questionnaire_question (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_questionnaire_id    BIGINT       NOT NULL REFERENCES job_questionnaire(id) ON UPDATE CASCADE ON DELETE CASCADE,
    question_type_id        BIGINT       NOT NULL REFERENCES lookup_question_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    prompt_text             VARCHAR(500) NOT NULL,
    options_json            JSONB,
    is_required             BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order              INTEGER      NOT NULL DEFAULT 1,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_questionnaire_sort_order CHECK (sort_order >= 1)
);
CREATE INDEX idx_questionnaire_question_q_id ON job_questionnaire_question (job_questionnaire_id, sort_order);

CREATE TRIGGER trg_job_questionnaire_question_updated_at
    BEFORE UPDATE ON job_questionnaire_question
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 4. job_application (Core high-volume transactional table - soft-delete)
--    Note: Non-partitioned to enforce exact UNIQUE(job_requirement_id,
--    candidate_profile_id). Status history & search logs are RANGE-partitioned.
-- ----------------------------------------------------------------------------
CREATE TABLE job_application (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_requirement_id          BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_profile_id        BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_resume_version_id BIGINT       REFERENCES candidate_resume_version(id) ON UPDATE CASCADE ON DELETE SET NULL,
    application_status_id       BIGINT       NOT NULL REFERENCES lookup_application_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    source_channel              VARCHAR(40)  NOT NULL DEFAULT 'direct',
    cover_note                  VARCHAR(2000),
    applied_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_status_changed_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at                  TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by                  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    deleted_at                  TIMESTAMPTZ,
    CONSTRAINT uq_job_application_job_candidate UNIQUE (job_requirement_id, candidate_profile_id)
);

CREATE INDEX idx_job_application_job_status_time ON job_application (job_requirement_id, application_status_id, applied_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_job_application_candidate_time ON job_application (candidate_profile_id, applied_at DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_job_application_status_id ON job_application (application_status_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_job_application_updated_at
    BEFORE UPDATE ON job_application
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE job_application IS 'Core hiring application entity. History transitions live in RANGE-partitioned application_status_history.';
COMMENT ON COLUMN job_application.cover_note IS '[Personal] Candidate cover note attached to application.';

-- ----------------------------------------------------------------------------
-- 5. job_application_answer (Responses to job screening questionnaire)
-- ----------------------------------------------------------------------------
CREATE TABLE job_application_answer (
    id                           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_application_id           BIGINT       NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE CASCADE,
    job_questionnaire_question_id BIGINT      NOT NULL REFERENCES job_questionnaire_question(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    answer_text                  VARCHAR(2000),
    answer_json                  JSONB,
    created_at                   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by                   BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at                   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by                   BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_job_application_answer UNIQUE (job_application_id, job_questionnaire_question_id)
);
CREATE INDEX idx_job_application_answer_question_id ON job_application_answer (job_questionnaire_question_id);

CREATE TRIGGER trg_job_application_answer_updated_at
    BEFORE UPDATE ON job_application_answer
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN job_application_answer.answer_text IS '[Personal] Candidate answer text for screening questions.';

-- ----------------------------------------------------------------------------
-- 6. job_shortlist (Referenced by Phase 3 Sourcing & Consultant Requests)
-- ----------------------------------------------------------------------------
CREATE TABLE job_shortlist (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_requirement_id      BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_application_id      BIGINT       REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE SET NULL,
    shortlisted_by_user_id  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    rank_score              NUMERIC(5,2),
    note_text               VARCHAR(500),
    is_active               BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_job_shortlist_job_candidate UNIQUE (job_requirement_id, candidate_profile_id),
    CONSTRAINT chk_job_shortlist_rank CHECK (rank_score IS NULL OR rank_score BETWEEN 0 AND 100)
);
CREATE INDEX idx_job_shortlist_candidate_id ON job_shortlist (candidate_profile_id) WHERE is_active = TRUE;
CREATE INDEX idx_job_shortlist_org_id ON job_shortlist (organisation_id) WHERE is_active = TRUE;

CREATE TRIGGER trg_job_shortlist_updated_at
    BEFORE UPDATE ON job_shortlist
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 7. job_interview (Pipeline stage: interviewed)
-- ----------------------------------------------------------------------------
CREATE TABLE job_interview (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_application_id      BIGINT       NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE CASCADE,
    round_number            SMALLINT     NOT NULL DEFAULT 1,
    interview_mode_id       BIGINT       NOT NULL REFERENCES lookup_interview_mode(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    interview_status_id     BIGINT       NOT NULL REFERENCES lookup_interview_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    interviewer_user_id     BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE SET NULL,
    scheduled_start_at      TIMESTAMPTZ  NOT NULL,
    scheduled_end_at        TIMESTAMPTZ  NOT NULL,
    meeting_location_ref    VARCHAR(300),
    feedback_score          NUMERIC(5,2),
    feedback_summary        VARCHAR(2000),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_job_interview_round CHECK (round_number >= 1),
    CONSTRAINT chk_job_interview_times CHECK (scheduled_end_at > scheduled_start_at),
    CONSTRAINT chk_job_interview_score CHECK (feedback_score IS NULL OR feedback_score BETWEEN 0 AND 100)
);
CREATE INDEX idx_job_interview_application_id ON job_interview (job_application_id, round_number);
CREATE INDEX idx_job_interview_interviewer_time ON job_interview (interviewer_user_id, scheduled_start_at) WHERE interviewer_user_id IS NOT NULL;

CREATE TRIGGER trg_job_interview_updated_at
    BEFORE UPDATE ON job_interview
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN job_interview.feedback_summary IS '[Internal] Interviewer evaluation notes; restricted to hiring org.';

-- ----------------------------------------------------------------------------
-- 8. job_offer (Pipeline stage: offered)
-- ----------------------------------------------------------------------------
CREATE TABLE job_offer (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_application_id      BIGINT        NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    offer_status_id         BIGINT        NOT NULL REFERENCES lookup_offer_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    offered_annual_salary   NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    proposed_start_date     DATE          NOT NULL,
    offered_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    expires_at              TIMESTAMPTZ   NOT NULL,
    responded_at            TIMESTAMPTZ,
    offer_document_uri      VARCHAR(500),
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_job_offer_salary CHECK (offered_annual_salary >= 0),
    CONSTRAINT chk_job_offer_ccy_upper CHECK (currency_code = UPPER(currency_code)),
    CONSTRAINT chk_job_offer_expiry CHECK (expires_at > offered_at)
);
CREATE INDEX idx_job_offer_application_id ON job_offer (job_application_id);
CREATE INDEX idx_job_offer_status_id ON job_offer (offer_status_id);

CREATE TRIGGER trg_job_offer_updated_at
    BEFORE UPDATE ON job_offer
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN job_offer.offered_annual_salary IS '[Sensitive] Fixed-precision decimal offer amount paired with currency_code.';
COMMENT ON COLUMN job_offer.offer_document_uri IS '[Sensitive] Signed storage pointer to offer letter PDF.';

-- ----------------------------------------------------------------------------
-- 9. job_join_record (Pipeline stage: joined)
-- ----------------------------------------------------------------------------
CREATE TABLE job_join_record (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_application_id      BIGINT       NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_offer_id            BIGINT       NOT NULL REFERENCES job_offer(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    actual_join_date        DATE         NOT NULL,
    employer_employee_ref   VARCHAR(80),
    confirmed_by_user_id    BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    confirmed_at            TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_job_join_application UNIQUE (job_application_id),
    CONSTRAINT uq_job_join_offer UNIQUE (job_offer_id)
);

CREATE TRIGGER trg_job_join_record_updated_at
    BEFORE UPDATE ON job_join_record
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 10. job_rejection_record (Pipeline stage: rejected)
-- ----------------------------------------------------------------------------
CREATE TABLE job_rejection_record (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_application_id      BIGINT       NOT NULL REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    rejected_at_status_id   BIGINT       NOT NULL REFERENCES lookup_application_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    reason_code             VARCHAR(60)  NOT NULL,
    reason_notes            VARCHAR(1000),
    rejected_by_user_id     BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    rejected_at             TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_job_rejection_application UNIQUE (job_application_id)
);

CREATE TRIGGER trg_job_rejection_record_updated_at
    BEFORE UPDATE ON job_rejection_record
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN job_rejection_record.reason_notes IS '[Internal] Internal rejection justification; not exposed verbatim to candidate.';

-- ----------------------------------------------------------------------------
-- 11. candidate_saved_job (Candidate bookmarks on jobs)
-- ----------------------------------------------------------------------------
CREATE TABLE candidate_saved_job (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE CASCADE,
    job_requirement_id      BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE CASCADE,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_candidate_saved_job UNIQUE (candidate_profile_id, job_requirement_id)
);
CREATE INDEX idx_candidate_saved_job_req_id ON candidate_saved_job (job_requirement_id);

CREATE TRIGGER trg_candidate_saved_job_updated_at
    BEFORE UPDATE ON candidate_saved_job
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
