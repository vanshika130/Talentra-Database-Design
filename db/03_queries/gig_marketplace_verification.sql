-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/gig_marketplace_verification.sql
-- Module: Gig Marketplace (Marketplace, Overlap Guard, Earnings & Ratings)
-- ============================================================================

-- 1. Verify EXCLUDE USING gist non-overlap constraint exists (Backlog B35)
SELECT
    conname AS constraint_name,
    pg_get_constraintdef(oid) AS constraint_definition
FROM pg_constraint
WHERE conrelid = 'gig_assignment'::regclass
  AND contype = 'x';

-- 2. Marketplace summary view
SELECT *
FROM vw_gig_marketplace_summary
ORDER BY window_start_at DESC
LIMIT 20;

-- 3. Gig worker reputation leaderboard
SELECT *
FROM vw_gig_worker_reputation
ORDER BY avg_rating_score DESC NULLS LAST, total_assignments DESC
LIMIT 20;

-- 4. Latest reconciled external earnings per assignment
SELECT DISTINCT ON (ges.gig_assignment_id)
    ges.gig_assignment_id,
    ga.gig_worker_profile_id,
    ges.source_system_code,
    ges.estimated_amount,
    ges.total_amount,
    ges.projected_amount,
    ges.currency_code,
    ges.reconciled_at
FROM gig_earnings_snapshot ges
JOIN gig_assignment ga ON ga.id = ges.gig_assignment_id
ORDER BY ges.gig_assignment_id, ges.reconciled_at DESC;
