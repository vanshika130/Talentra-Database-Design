-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/07_sourcing_and_consultants/03_views_and_helpers.sql
-- Module: Sourcing and Consultant Requests (Phase 3)
-- Purpose: Consultant-safe view & bulk outreach performance summary view.
-- Standards: Section 5 (Rule Group 8 prefix: vw_)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE OR REPLACE VIEW vw_consultant_open_requests AS
SELECT
    sr.id AS sourcing_request_id,
    sr.consultant_user_id,
    sr.job_requirement_id,
    jr.job_code,
    jr.title_text AS job_title,
    o.display_name AS organisation_name,
    srs.code AS request_status_code,
    sr.requested_at,
    sr.decided_at
FROM sourcing_request sr
JOIN job_requirement jr ON jr.id = sr.job_requirement_id AND jr.deleted_at IS NULL AND jr.is_open_to_consultants = TRUE
JOIN organisation o ON o.id = sr.organisation_id
JOIN lookup_sourcing_request_status srs ON srs.id = sr.request_status_id;

CREATE OR REPLACE VIEW vw_outreach_batch_performance AS
SELECT
    ob.id AS outreach_batch_id,
    ob.organisation_id,
    ob.batch_code,
    obs.code AS batch_status_code,
    cc.code AS contact_channel_code,
    COUNT(orr.id) AS recipient_count,
    COUNT(orr.id) FILTER (WHERE ors.code = 'delivered') AS delivered_count,
    COUNT(orr.id) FILTER (WHERE ors.code = 'opened') AS opened_count,
    COUNT(orr.id) FILTER (WHERE ors.code = 'replied') AS replied_count,
    COUNT(orr.id) FILTER (WHERE ors.code IN ('bounced', 'failed')) AS failed_count,
    COUNT(orr.id) FILTER (WHERE ors.code = 'blocked') AS blocked_count
FROM outreach_batch ob
JOIN lookup_outreach_batch_status obs ON obs.id = ob.batch_status_id
JOIN lookup_contact_channel cc ON cc.id = ob.contact_channel_id
LEFT JOIN outreach_recipient orr ON orr.outreach_batch_id = ob.id
LEFT JOIN lookup_outreach_recipient_status ors ON ors.id = orr.recipient_status_id
GROUP BY ob.id, obs.code, cc.code;
