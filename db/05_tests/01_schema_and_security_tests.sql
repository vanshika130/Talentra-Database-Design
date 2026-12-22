-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/05_tests/01_schema_and_security_tests.sql
-- Purpose: Automated SQL test suite validating schema completeness, Rule
--          Groups 1-10, Section 3 access/security guards, append-only
--          immutability, non-overlapping windows, and wallet reconciliation.
-- Run:     psql -v ON_ERROR_STOP=1 -U talentra_admin -d talentra -f ...
-- Safety:  Runs inside a transaction and ROLLS BACK all test records.
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

BEGIN;

DO $$
DECLARE
    v_logical_tables    INTEGER;
    v_partitions        INTEGER;
    v_float_cols        INTEGER;
    v_variance_rows     INTEGER;
    v_blocked           BOOLEAN;
BEGIN
    -- ------------------------------------------------------------------------
    -- TEST 1: Schema Completeness (175 logical base tables, 90 partitions)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_logical_tables
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_type = 'BASE TABLE'
      AND table_name NOT LIKE 'part_%';

    IF v_logical_tables < 175 THEN
        RAISE EXCEPTION '[FAIL] Expected >= 175 logical base tables, found %.', v_logical_tables;
    END IF;
    RAISE NOTICE '[PASS] Logical base tables count: %', v_logical_tables;

    SELECT COUNT(*) INTO v_partitions
    FROM pg_inherits i
    JOIN pg_class parent ON parent.oid = i.inhparent
    WHERE parent.relkind = 'p';

    IF v_partitions < 90 THEN
        RAISE EXCEPTION '[FAIL] Expected >= 90 physical partitions, found %.', v_partitions;
    END IF;
    RAISE NOTICE '[PASS] Physical partitions count: %', v_partitions;

    -- ------------------------------------------------------------------------
    -- TEST 2: No Floating-Point Columns (Section 5 Rule Group 3)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_float_cols
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND data_type IN ('real', 'double precision');

    IF v_float_cols > 0 THEN
        RAISE EXCEPTION '[FAIL] Found % floating-point columns (Rule Group 3 prohibits float/real/double).', v_float_cols;
    END IF;
    RAISE NOTICE '[PASS] Zero floating-point columns detected.';

    -- ------------------------------------------------------------------------
    -- TEST 3: Lowercase Email CHECK Constraint (app_user)
    -- ------------------------------------------------------------------------
    BEGIN
        INSERT INTO app_user (account_email) VALUES ('UPPERCASE@EXAMPLE.COM');
        RAISE EXCEPTION '[FAIL] Uppercase email was accepted!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE '[PASS] Uppercase email rejected by CHECK constraint.';
    END;

    -- ------------------------------------------------------------------------
    -- TEST 4: Rule Group 9 - licence positive max_users / max_devices_per_user
    -- ------------------------------------------------------------------------
    INSERT INTO app_user (account_email) VALUES ('sec_test_user@talentra.test');
    INSERT INTO account (account_code, account_name, account_status_id, billing_email, created_by, updated_by)
    VALUES (
        'ACC-SEC-TEST', 'Security Test Account',
        (SELECT id FROM lookup_account_status WHERE code = 'active'),
        'sec_billing@talentra.test',
        (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test'),
        (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test')
    );

    BEGIN
        INSERT INTO licence (account_id, licence_code, licence_status_id, max_users, max_devices_per_user, starts_at, created_by, updated_by)
        VALUES (
            (SELECT id FROM account WHERE account_code = 'ACC-SEC-TEST'),
            'LIC-ZERO-TEST',
            (SELECT id FROM lookup_licence_status WHERE code = 'active'),
            0, 2, NOW(),
            (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test'),
            (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test')
        );
        RAISE EXCEPTION '[FAIL] Licence with max_users=0 was accepted!';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE '[PASS] Licence max_users=0 rejected by CHECK constraint.';
    END;

    -- ------------------------------------------------------------------------
    -- TEST 5: Append-Only Guard on audit_event_log (UPDATE/DELETE blocked)
    -- ------------------------------------------------------------------------
    INSERT INTO audit_event_log (
        actor_user_id, audit_action_id, entity_name, entity_id,
        module_code, occurred_at, created_by, updated_by
    ) VALUES (
        (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test'),
        (SELECT id FROM lookup_audit_action WHERE code = 'login_success'),
        'app_user', 1, 'administration', TIMESTAMPTZ '2026-12-15 10:00:00+00',
        (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test'),
        (SELECT id FROM app_user WHERE account_email = 'sec_test_user@talentra.test')
    );

    BEGIN
        UPDATE audit_event_log SET entity_name = 'tampered' WHERE entity_name = 'app_user' AND module_code = 'administration';
        RAISE EXCEPTION '[FAIL] UPDATE on append-only audit_event_log succeeded!';
    EXCEPTION WHEN integrity_constraint_violation THEN
        RAISE NOTICE '[PASS] UPDATE blocked on append-only audit_event_log.';
    END;

    BEGIN
        DELETE FROM audit_event_log WHERE entity_name = 'app_user' AND module_code = 'administration';
        RAISE EXCEPTION '[FAIL] DELETE on append-only audit_event_log succeeded!';
    EXCEPTION WHEN integrity_constraint_violation THEN
        RAISE NOTICE '[PASS] DELETE blocked on append-only audit_event_log.';
    END;

    -- ------------------------------------------------------------------------
    -- TEST 6: Wallet Reconciliation Variance Check (must be 0)
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_variance_rows
    FROM vw_wallet_balance_reconciliation
    WHERE variance_credits <> 0;

    IF v_variance_rows > 0 THEN
        RAISE EXCEPTION '[FAIL] Found % wallet accounts with non-zero ledger variance!', v_variance_rows;
    END IF;
    RAISE NOTICE '[PASS] Wallet balance reconciliation variance = 0 across all accounts.';

    -- ------------------------------------------------------------------------
    -- TEST 7: Section 3 Blocking Helper & Consultant-Open Trigger Existence
    -- ------------------------------------------------------------------------
    SELECT fn_is_candidate_blocked(-1, -1, -1) INTO v_blocked;
    IF v_blocked IS TRUE THEN
        RAISE EXCEPTION '[FAIL] Unexpected block status for non-existent IDs.';
    END IF;
    RAISE NOTICE '[PASS] fn_is_candidate_blocked() executed cleanly.';

    IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_sourcing_request_consultant_open' AND NOT tgisinternal) THEN
        RAISE EXCEPTION '[FAIL] Missing trigger trg_sourcing_request_consultant_open (B46).';
    END IF;
    RAISE NOTICE '[PASS] Trigger trg_sourcing_request_consultant_open present (B46).';

    IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'trg_outreach_recipient_block_guard' AND NOT tgisinternal) THEN
        RAISE EXCEPTION '[FAIL] Missing trigger trg_outreach_recipient_block_guard.';
    END IF;
    RAISE NOTICE '[PASS] Trigger trg_outreach_recipient_block_guard present (Section 3).';

    -- ------------------------------------------------------------------------
    -- TEST 8: Exclusion Constraints Present (B35 Gig & B47 Subscription)
    -- ------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'excl_gig_assignment_no_overlap' AND contype = 'x') THEN
        RAISE EXCEPTION '[FAIL] Missing exclusion constraint excl_gig_assignment_no_overlap (B35).';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'excl_subscription_no_overlap_per_licence' AND contype = 'x') THEN
        RAISE EXCEPTION '[FAIL] Missing exclusion constraint excl_subscription_no_overlap_per_licence (B47).';
    END IF;
    RAISE NOTICE '[PASS] Both EXCLUDE USING gist constraints verified (B35 & B47).';

    RAISE NOTICE '[SUMMARY] All automated schema & security assertions PASSED.';
END;
$$;

ROLLBACK;
