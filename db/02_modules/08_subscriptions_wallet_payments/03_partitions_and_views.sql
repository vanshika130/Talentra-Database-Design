-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/08_subscriptions_wallet_payments/03_partitions_and_views.sql
-- Module: Subscriptions, Wallet, Payments and Download History (Phase 3)
-- Purpose: Monthly RANGE-partitioned append-only profile_download_history
--          (Rule Group 10) and subscription/wallet reconciliation views.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. profile_download_history (RANGE partitioned monthly, append-only)
--    Tracks actor, subject candidate, timestamp, and credit deduction.
-- ----------------------------------------------------------------------------
CREATE TABLE profile_download_history (
    id                          BIGINT GENERATED ALWAYS AS IDENTITY,
    actor_user_id               BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    organisation_id             BIGINT        REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_profile_id        BIGINT        NOT NULL REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    candidate_resume_version_id BIGINT        REFERENCES candidate_resume_version(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    wallet_ledger_entry_id      BIGINT        REFERENCES wallet_ledger_entry(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    credits_deducted            NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    downloaded_at               TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_at                  TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by                  BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at                  TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by                  BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT pk_profile_download_history PRIMARY KEY (id, downloaded_at),
    CONSTRAINT chk_profile_download_credits CHECK (credits_deducted >= 0)
) PARTITION BY RANGE (downloaded_at);

CREATE INDEX idx_profile_download_actor_time ON profile_download_history (actor_user_id, downloaded_at DESC);
CREATE INDEX idx_profile_download_candidate_time ON profile_download_history (candidate_profile_id, downloaded_at DESC);

CREATE TRIGGER trg_profile_download_history_append_only
    BEFORE UPDATE OR DELETE ON profile_download_history
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

SELECT fn_create_monthly_partitions('profile_download_history', DATE '2026-11-01', 8);
CREATE TABLE part_profile_download_history_default
    PARTITION OF profile_download_history DEFAULT;

-- ----------------------------------------------------------------------------
-- 2. Read Views (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_account_subscription_status AS
SELECT
    s.id AS subscription_id,
    s.account_id,
    a.account_name,
    s.licence_id,
    sp.code AS plan_code,
    ss.code AS subscription_status_code,
    s.period_start_at,
    s.period_end_at,
    s.auto_renew,
    s.cancelled_at
FROM subscription s
JOIN account a ON a.id = s.account_id
JOIN subscription_plan sp ON sp.id = s.subscription_plan_id
JOIN lookup_subscription_status ss ON ss.id = s.subscription_status_id;

CREATE OR REPLACE VIEW vw_wallet_balance_reconciliation AS
SELECT
    wa.id AS wallet_account_id,
    wa.account_id,
    wa.cached_balance_credits,
    COALESCE(SUM(wle.credit_delta), 0.00) AS ledger_computed_balance,
    (wa.cached_balance_credits - COALESCE(SUM(wle.credit_delta), 0.00)) AS variance_credits,
    wa.currency_code
FROM wallet_account wa
LEFT JOIN wallet_ledger_entry wle ON wle.wallet_account_id = wa.id
GROUP BY wa.id;
