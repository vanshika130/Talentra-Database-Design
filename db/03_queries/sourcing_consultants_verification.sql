-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/sourcing_consultants_verification.sql
-- Module: Sourcing and Consultant Requests
-- ============================================================================

-- 1. Consultant-open sourcing requests view
SELECT * FROM vw_consultant_open_requests ORDER BY requested_at DESC LIMIT 20;

-- 2. Outreach batch delivery/response funnel
SELECT * FROM vw_outreach_batch_performance ORDER BY outreach_batch_id DESC LIMIT 20;

-- 3. Verify triggers enforcing consultant openness (B46) and blocking guard
SELECT
    tgname AS trigger_name,
    tgrelid::regclass AS table_name
FROM pg_trigger
WHERE NOT tgisinternal
  AND tgname IN ('trg_sourcing_request_consultant_open', 'trg_outreach_recipient_block_guard')
ORDER BY tgname;
