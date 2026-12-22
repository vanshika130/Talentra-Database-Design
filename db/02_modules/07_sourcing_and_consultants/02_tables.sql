-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/07_sourcing_and_consultants/02_tables.sql
-- Module: Sourcing and Consultant Requests (Phase 3)
-- Scope: Sourcing requests, consultant openness DB trigger (B46), append-only
--        decision history, bulk outreach batches & recipients (with Section 3
--        blocking guard), and sourcing shortlists linked to job_shortlist.
-- Standards: Section 3, Section 5 (Rule Groups 1-7), Backlog B37/B40/B43/B46
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. sourcing_request (Consultant request to source for an open requirement)
-- ----------------------------------------------------------------------------
CREATE TABLE sourcing_request (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job_requirement_id  BIGINT       NOT NULL REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    consultant_user_id  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    organisation_id     BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    request_status_id   BIGINT       NOT NULL REFERENCES lookup_sourcing_request_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    requested_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    decided_by_user_id  BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    decided_at          TIMESTAMPTZ,
    decision_note       VARCHAR(500),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_sourcing_request_job_consultant UNIQUE (job_requirement_id, consultant_user_id),
    CONSTRAINT chk_sourcing_request_decided_time CHECK (decided_at IS NULL OR decided_at >= requested_at)
);
CREATE INDEX idx_sourcing_request_consultant ON sourcing_request (consultant_user_id, request_status_id);
CREATE INDEX idx_sourcing_request_org_status ON sourcing_request (organisation_id, request_status_id);

CREATE TRIGGER trg_sourcing_request_updated_at
    BEFORE UPDATE ON sourcing_request
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- Backlog B46 / Section 3: Consultant can ONLY act on a requirement open to consultants
CREATE OR REPLACE FUNCTION fn_enforce_consultant_open_requirement()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_is_open BOOLEAN;
BEGIN
    SELECT jr.is_open_to_consultants
      INTO v_is_open
    FROM job_requirement jr
    WHERE jr.id = NEW.job_requirement_id
      AND jr.deleted_at IS NULL;

    IF v_is_open IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'Job requirement % is not open to consultants.', NEW.job_requirement_id
            USING ERRCODE = 'check_violation';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_sourcing_request_consultant_open
    BEFORE INSERT OR UPDATE OF job_requirement_id ON sourcing_request
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_consultant_open_requirement();

-- ----------------------------------------------------------------------------
-- 2. sourcing_request_decision_history (Append-only accept/decline audit)
-- ----------------------------------------------------------------------------
CREATE TABLE sourcing_request_decision_history (
    id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sourcing_request_id BIGINT       NOT NULL REFERENCES sourcing_request(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    from_status_id      BIGINT       REFERENCES lookup_sourcing_request_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    to_status_id        BIGINT       NOT NULL REFERENCES lookup_sourcing_request_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    decided_by_user_id  BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    decision_note       VARCHAR(500),
    decided_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by          BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT
);
CREATE INDEX idx_sourcing_decision_hist_req_time ON sourcing_request_decision_history (sourcing_request_id, decided_at DESC);

CREATE TRIGGER trg_sourcing_decision_history_append_only
    BEFORE UPDATE OR DELETE ON sourcing_request_decision_history
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

-- ----------------------------------------------------------------------------
-- 3. outreach_batch (Bulk candidate outreach campaigns)
-- ----------------------------------------------------------------------------
CREATE TABLE outreach_batch (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    organisation_id         BIGINT       NOT NULL REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_requirement_id      BIGINT       REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE SET NULL,
    contact_channel_id      BIGINT       NOT NULL REFERENCES lookup_contact_channel(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    batch_status_id         BIGINT       NOT NULL REFERENCES lookup_outreach_batch_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    batch_code              VARCHAR(50)  NOT NULL,
    subject_line            VARCHAR(200),
    message_template_ref    VARCHAR(150),
    total_recipients        INTEGER      NOT NULL DEFAULT 0,
    scheduled_at            TIMESTAMPTZ,
    completed_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_outreach_batch_org_code UNIQUE (organisation_id, batch_code),
    CONSTRAINT chk_outreach_batch_recipients CHECK (total_recipients >= 0),
    CONSTRAINT chk_outreach_batch_times CHECK (completed_at IS NULL OR scheduled_at IS NULL OR completed_at >= scheduled_at)
);
CREATE INDEX idx_outreach_batch_org_status ON outreach_batch (organisation_id, batch_status_id);

CREATE TRIGGER trg_outreach_batch_updated_at
    BEFORE UPDATE ON outreach_batch
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 4. outreach_recipient (Per-candidate delivery tracking + Section 3 block guard)
-- ----------------------------------------------------------------------------
CREATE TABLE outreach_recipient (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    outreach_batch_id       BIGINT       NOT NULL REFERENCES outreach_batch(id) ON UPDATE CASCADE ON DELETE CASCADE,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    recipient_status_id     BIGINT       NOT NULL REFERENCES lookup_outreach_recipient_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    external_delivery_ref   VARCHAR(150),
    sent_at                 TIMESTAMPTZ,
    delivered_at            TIMESTAMPTZ,
    responded_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_outreach_recipient_batch_candidate UNIQUE (outreach_batch_id, candidate_profile_id)
);
CREATE INDEX idx_outreach_recipient_candidate_id ON outreach_recipient (candidate_profile_id);
CREATE INDEX idx_outreach_recipient_status_id ON outreach_recipient (outreach_batch_id, recipient_status_id);

CREATE TRIGGER trg_outreach_recipient_updated_at
    BEFORE UPDATE ON outreach_recipient
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE OR REPLACE FUNCTION fn_enforce_outreach_not_blocked()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_org_id     BIGINT;
    v_creator_id BIGINT;
BEGIN
    SELECT ob.organisation_id, ob.created_by
      INTO v_org_id, v_creator_id
    FROM outreach_batch ob
    WHERE ob.id = NEW.outreach_batch_id;

    IF fn_is_candidate_blocked(NEW.candidate_profile_id, v_creator_id, v_org_id) THEN
        RAISE EXCEPTION 'Candidate % has blocked outreach from user % or organisation %.',
            NEW.candidate_profile_id, v_creator_id, v_org_id
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_outreach_recipient_block_guard
    BEFORE INSERT ON outreach_recipient
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_outreach_not_blocked();

-- ----------------------------------------------------------------------------
-- 5. sourcing_shortlist_entry (Links directly to Module 2 job_shortlist!)
-- ----------------------------------------------------------------------------
CREATE TABLE sourcing_shortlist_entry (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sourcing_request_id     BIGINT       NOT NULL REFERENCES sourcing_request(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    job_shortlist_id        BIGINT       NOT NULL REFERENCES job_shortlist(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_profile_id    BIGINT       NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    submitted_by_user_id    BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    note_text               VARCHAR(500),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_sourcing_shortlist_req_item UNIQUE (sourcing_request_id, job_shortlist_id)
);
CREATE INDEX idx_sourcing_shortlist_candidate_id ON sourcing_shortlist_entry (candidate_profile_id);

CREATE TRIGGER trg_sourcing_shortlist_entry_updated_at
    BEFORE UPDATE ON sourcing_shortlist_entry
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE sourcing_shortlist_entry IS 'Candidate sourcing shortlist referencing Jobs and Applications job_shortlist (Section 7).';
