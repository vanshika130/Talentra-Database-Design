-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/05_gig_marketplace/03_views_and_helpers.sql
-- Module: Gig Marketplace (Individual Module - Phase 2/3)
-- Purpose: Read-optimized views for marketplace demand & gig worker reputation.
-- Standards: Section 5 (Rule Group 8 prefix: vw_)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE OR REPLACE VIEW vw_gig_marketplace_summary AS
SELECT
    gr.id AS gig_request_id,
    gr.organisation_id,
    o.display_name AS requester_name,
    gr.gig_code,
    gr.title_text,
    pt.code AS pricing_type_code,
    rs.code AS request_status_code,
    gr.price_amount,
    gr.currency_code,
    gr.window_start_at,
    gr.window_end_at,
    gr.workers_needed,
    COUNT(DISTINCT ga.id) AS application_count,
    COUNT(DISTINCT gass.id) AS assignment_count
FROM gig_request gr
JOIN organisation o ON o.id = gr.organisation_id
JOIN lookup_gig_pricing_type pt ON pt.id = gr.pricing_type_id
JOIN lookup_gig_request_status rs ON rs.id = gr.request_status_id
LEFT JOIN gig_application ga ON ga.gig_request_id = gr.id
LEFT JOIN gig_assignment gass ON gass.gig_request_id = gr.id AND gass.is_active = TRUE
WHERE gr.deleted_at IS NULL
GROUP BY gr.id, o.display_name, pt.code, rs.code;

CREATE OR REPLACE VIEW vw_gig_worker_reputation AS
SELECT
    gwp.id AS gig_worker_profile_id,
    gwp.display_name,
    gwp.is_available,
    gwp.is_verified,
    gwp.default_charge_rate,
    gwp.currency_code,
    COUNT(DISTINCT gass.id) AS total_assignments,
    COUNT(DISTINCT grt.id) AS rating_count,
    ROUND(AVG(grt.rating_score), 2) AS avg_rating_score
FROM gig_worker_profile gwp
LEFT JOIN gig_assignment gass ON gass.gig_worker_profile_id = gwp.id
LEFT JOIN gig_rating grt ON grt.gig_assignment_id = gass.id
WHERE gwp.deleted_at IS NULL
GROUP BY gwp.id;
