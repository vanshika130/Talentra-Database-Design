-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/subscriptions_wallet_payments_verification.sql
-- Module: Subscriptions, Wallet, Payments and Download History
-- ============================================================================

-- 1. Verify non-overlapping subscription exclusion constraint (B47 / Rule Group 10)
SELECT
    conname AS constraint_name,
    pg_get_constraintdef(oid) AS constraint_definition
FROM pg_constraint
WHERE conrelid = 'subscription'::regclass
  AND contype = 'x';

-- 2. Wallet ledger reconciliation check (variance_credits should always be 0.00)
SELECT * FROM vw_wallet_balance_reconciliation WHERE variance_credits <> 0;

-- 3. Active subscription status overview
SELECT * FROM vw_account_subscription_status ORDER BY period_end_at DESC LIMIT 20;

-- 4. Partition-pruned profile download audit (Dec 2026)
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    actor_user_id,
    candidate_profile_id,
    credits_deducted,
    downloaded_at
FROM profile_download_history
WHERE downloaded_at >= TIMESTAMPTZ '2026-12-01 00:00:00+00'
  AND downloaded_at <  TIMESTAMPTZ '2027-01-01 00:00:00+00'
ORDER BY downloaded_at DESC;
