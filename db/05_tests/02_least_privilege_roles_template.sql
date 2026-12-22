-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/05_tests/02_least_privilege_roles_template.sql
-- Purpose: Production least-privilege RBAC role template enforcing Rule Group 4
--          & 10 at the PostgreSQL GRANT layer (in addition to triggers!).
-- Note:    Review and set strong passwords from your secrets manager before
--          applying in staging/production.
-- ============================================================================

-- 1. Create least-privilege database roles (idempotent guard)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'talentra_app_rw') THEN
        CREATE ROLE talentra_app_rw NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'talentra_readonly_analyst') THEN
        CREATE ROLE talentra_readonly_analyst NOLOGIN;
    END IF;
END;
$$;

-- 2. Application Read/Write Role: default table access
GRANT USAGE ON SCHEMA public TO talentra_app_rw;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO talentra_app_rw;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO talentra_app_rw;

-- 3. Defense-in-Depth: REVOKE UPDATE/DELETE on ALL append-only audit & ledger tables
REVOKE UPDATE, DELETE, TRUNCATE ON
    audit_event_log,
    system_error_log,
    wallet_ledger_entry,
    payment_ledger_entry,
    profile_download_history,
    candidate_profile_view_history,
    candidate_activity_log,
    candidate_shortlist_history,
    application_status_history,
    candidate_job_search_history,
    organisation_verification_event,
    gig_earnings_snapshot,
    device_session_revocation_event,
    login_attempt,
    sourcing_request_decision_history,
    referral_event,
    notification_delivery,
    social_share_event
FROM talentra_app_rw;

-- 4. Read-Only Analytics Role: SELECT only on analytical objects & summary views
GRANT USAGE ON SCHEMA public TO talentra_readonly_analyst;
GRANT SELECT ON
    anl_dim_date,
    anl_dim_geography,
    anl_dim_organisation,
    anl_dim_job_requirement,
    anl_dim_candidate,
    anl_dim_gig_worker,
    anl_fact_application,
    anl_fact_gig_assignment,
    anl_fact_revenue_transaction,
    anl_fact_profile_engagement,
    anl_agg_daily_hiring_pipeline,
    anl_agg_daily_gig_marketplace,
    anl_mv_platform_kpi_snapshot,
    vw_job_pipeline_summary,
    vw_gig_marketplace_summary,
    vw_wallet_balance_reconciliation
TO talentra_readonly_analyst;

-- Explicitly deny raw sensitive credential & PII verification tables to analysts
REVOKE ALL ON user_credential, user_identity_verification, user_session, organisation_tax_identifier
FROM talentra_readonly_analyst;
