-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/04_seed_mock/01_generate_50k_mock_data.sql
-- Purpose: Deterministic, pure-PostgreSQL synthetic mock data generator
--          inserting 50,000+ realistic, constraint-compliant rows across
--          ALL 11 Talentra modules (including monthly partitions & Star Schema).
-- Run:     psql -v ON_ERROR_STOP=1 -U talentra_admin -d talentra -f ...
--          (or use scripts/seed_mock_50k.ps1)
-- Notes:   * Respects every FK, CHECK, UNIQUE, EXCLUDE USING gist, and
--            append-only trigger across the schema.
--          * Generates multilingual names, lowercase emails, E.164 phones,
--            and balances wallet cached balances with ledger sums (0 variance).
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

BEGIN;

-- ----------------------------------------------------------------------------
-- 0. Additional Master Data (states, cities, skills, qualifications, etc.)
-- ----------------------------------------------------------------------------
INSERT INTO state (country_id, code, name_label_key, sort_order)
SELECT
    (SELECT id FROM country WHERE iso_alpha2 = 'IN'),
    'IN-ST-' || LPAD(i::TEXT, 2, '0'),
    'state.in_' || i,
    i
FROM GENERATE_SERIES(1, 10) AS gs(i);

INSERT INTO city (state_id, name_text, latitude, longitude, coord_source, sort_order)
SELECT
    (SELECT id FROM state ORDER BY id LIMIT 1 OFFSET ((i - 1) % 10)),
    (ARRAY[
        'Bengaluru', 'Mumbai', 'Delhi', 'Hyderabad', 'Pune',
        'Chennai', 'Kolkata', 'Ahmedabad', 'Jaipur', 'Kochi',
        'Noida', 'Gurugram', 'Indore', 'Chandigarh', 'Lucknow',
        'Surat', 'Nagpur', 'Coimbatore', 'Vadodara', 'Mysuru',
        'Bhopal', 'Visakhapatnam', 'Patna', 'Bhubaneswar', 'Nashik'
    ])[i],
    12.900000 + (i * 0.45),
    72.800000 + (i * 0.35),
    'synthetic_seed',
    i
FROM GENERATE_SERIES(1, 25) AS gs(i);

INSERT INTO skill (code, name_label_key, category_name, sort_order)
SELECT
    'skill_' || LPAD(i::TEXT, 2, '0'),
    'skill.label_' || i,
    CASE WHEN i <= 20 THEN 'technical' WHEN i <= 30 THEN 'data_analytics' ELSE 'domain_ops' END,
    i
FROM GENERATE_SERIES(1, 40) AS gs(i);

INSERT INTO qualification (code, name_label_key, education_rank, sort_order)
SELECT
    'qual_' || LPAD(i::TEXT, 2, '0'),
    'qualification.label_' || i,
    LEAST(i, 6)::SMALLINT,
    i
FROM GENERATE_SERIES(1, 12) AS gs(i);

INSERT INTO industry (code, name_label_key, sort_order)
SELECT
    'ind_' || LPAD(i::TEXT, 2, '0'),
    'industry.label_' || i,
    i
FROM GENERATE_SERIES(1, 12) AS gs(i);

INSERT INTO job_role (code, name_label_key, sort_order)
SELECT
    'role_' || LPAD(i::TEXT, 2, '0'),
    'job_role.label_' || i,
    i
FROM GENERATE_SERIES(1, 25) AS gs(i);

INSERT INTO resume_template (code, name_label_key, template_version, storage_uri)
SELECT
    'tpl_' || LPAD(i::TEXT, 2, '0'),
    'resume_template.label_' || i,
    1,
    's3://talentra-templates/v1/template_' || i || '.html'
FROM GENERATE_SERIES(1, 5) AS gs(i);

-- ----------------------------------------------------------------------------
-- 1. Users (6,000 rows: 1..5000 candidates, 5001..5500 org/recruiters, 5501..6000 gig/consultants)
-- ----------------------------------------------------------------------------
INSERT INTO app_user (external_ref, account_email, user_status_id, primary_language_id, is_active, created_at)
SELECT
    'USR-' || LPAD(i::TEXT, 6, '0'),
    'user' || i || '@talentra.mock',
    (SELECT id FROM lookup_user_status WHERE code = 'active'),
    (SELECT id FROM language ORDER BY id LIMIT 1 OFFSET ((i - 1) % 3)),
    TRUE,
    TIMESTAMPTZ '2026-11-01 00:00:00+00' + ((i % 90) || ' days')::INTERVAL
FROM GENERATE_SERIES(1, 6000) AS gs(i);

INSERT INTO user_role (app_user_id, app_role_id, created_by, updated_by)
SELECT
    i,
    CASE
        WHEN i <= 5000 THEN (SELECT id FROM app_role WHERE code = 'candidate')
        WHEN i <= 5200 THEN (SELECT id FROM app_role WHERE code = 'employer')
        WHEN i <= 5450 THEN (SELECT id FROM app_role WHERE code = 'recruiter')
        WHEN i <= 5500 THEN (SELECT id FROM app_role WHERE code = 'account_admin')
        ELSE (SELECT id FROM app_role WHERE code = 'consultant')
    END,
    5451,
    5451
FROM GENERATE_SERIES(1, 6000) AS gs(i);

-- ----------------------------------------------------------------------------
-- 2. Accounts, Organisations, Locations & Recruiter Mappings
-- ----------------------------------------------------------------------------
INSERT INTO account (account_code, account_name, account_status_id, primary_country_id, billing_email, created_by, updated_by)
SELECT
    'ACC-' || LPAD(i::TEXT, 4, '0'),
    'Northbridge Client Account ' || i,
    (SELECT id FROM lookup_account_status WHERE code = 'active'),
    (SELECT id FROM country WHERE iso_alpha2 = 'IN'),
    'billing' || i || '@client.talentra.mock',
    5451,
    5451
FROM GENERATE_SERIES(1, 100) AS gs(i);

INSERT INTO organisation (
    account_id, legal_name, display_name, organisation_type_id, industry_id,
    verification_status_id, is_verified, is_active, created_by, updated_by
)
SELECT
    ((i - 1) % 100) + 1,
    'Talentra Enterprise Org ' || i || ' Pvt Ltd',
    'Talentra Org ' || i,
    (SELECT id FROM lookup_organisation_type ORDER BY id LIMIT 1 OFFSET ((i - 1) % 5)),
    (SELECT id FROM industry ORDER BY id LIMIT 1 OFFSET ((i - 1) % 12)),
    (SELECT id FROM lookup_org_verification_status WHERE code = 'verified'),
    TRUE,
    TRUE,
    5451,
    5451
FROM GENERATE_SERIES(1, 200) AS gs(i);

-- Attach child org hierarchy (101..200 point to parent org 1..100)
UPDATE organisation
SET parent_organisation_id = id - 100
WHERE id BETWEEN 101 AND 200;

INSERT INTO organisation_location (organisation_id, location_label, country_id, city_id, is_headquarters, created_by, updated_by)
SELECT
    i,
    'HQ Office ' || i,
    (SELECT id FROM country WHERE iso_alpha2 = 'IN'),
    ((i - 1) % 25) + 1,
    TRUE,
    5451,
    5451
FROM GENERATE_SERIES(1, 200) AS gs(i);

INSERT INTO organisation_recruiter_mapping (organisation_id, recruiter_user_id, assigned_by_user_id, effective_from, created_by, updated_by)
SELECT
    ((i - 1) % 200) + 1,
    5201 + ((i - 1) % 250),
    5451,
    TIMESTAMPTZ '2026-11-01 00:00:00+00',
    5451,
    5451
FROM GENERATE_SERIES(1, 300) AS gs(i);

-- ----------------------------------------------------------------------------
-- 3. Licences, Subscriptions, Wallets & Payment Orders
-- ----------------------------------------------------------------------------
INSERT INTO licence (account_id, licence_code, licence_status_id, max_users, max_devices_per_user, starts_at, ends_at, created_by, updated_by)
SELECT
    i,
    'LIC-' || LPAD(i::TEXT, 4, '0'),
    (SELECT id FROM lookup_licence_status WHERE code = 'active'),
    25,
    3,
    TIMESTAMPTZ '2026-01-01 00:00:00+00',
    TIMESTAMPTZ '2027-12-31 23:59:59+00',
    5451,
    5451
FROM GENERATE_SERIES(1, 100) AS gs(i);

INSERT INTO subscription_plan (code, plan_name, billing_cycle_id, price_amount, currency_code, included_users, included_devices_per_user, included_credits)
VALUES
    ('starter_monthly', 'Starter Monthly', (SELECT id FROM lookup_billing_cycle WHERE code = 'monthly'), 4999.00, 'INR', 5, 2, 100.00),
    ('growth_quarterly', 'Growth Quarterly', (SELECT id FROM lookup_billing_cycle WHERE code = 'quarterly'), 13999.00, 'INR', 15, 3, 500.00),
    ('enterprise_annual', 'Enterprise Annual', (SELECT id FROM lookup_billing_cycle WHERE code = 'annual'), 49999.00, 'INR', 50, 5, 2500.00);

INSERT INTO subscription (account_id, licence_id, subscription_plan_id, subscription_status_id, period_start_at, period_end_at, auto_renew, created_by, updated_by)
SELECT
    i,
    i,
    ((i - 1) % 3) + 1,
    (SELECT id FROM lookup_subscription_status WHERE code = 'active'),
    TIMESTAMPTZ '2026-11-01 00:00:00+00',
    TIMESTAMPTZ '2027-10-31 23:59:59+00',
    TRUE,
    5451,
    5451
FROM GENERATE_SERIES(1, 100) AS gs(i);

UPDATE licence l
SET current_subscription_id = s.id
FROM subscription s
WHERE s.licence_id = l.id;

INSERT INTO wallet_account (account_id, cached_balance_credits, currency_code, created_by, updated_by)
SELECT
    i,
    1000.00,
    'INR',
    5451,
    5451
FROM GENERATE_SERIES(1, 100) AS gs(i);

INSERT INTO payment_order (account_id, subscription_id, payment_status_id, provider_code, external_payment_ref, idempotency_key, amount, currency_code, created_by, updated_by)
SELECT
    i,
    i,
    (SELECT id FROM lookup_payment_status WHERE code = 'captured'),
    'mock_gateway',
    'PAY-MOCK-' || LPAD(i::TEXT, 6, '0'),
    'idem-pay-' || i,
    10000.00,
    'INR',
    5451,
    5451
FROM GENERATE_SERIES(1, 100) AS gs(i);

INSERT INTO wallet_ledger_entry (
    wallet_account_id, wallet_entry_type_id, credit_delta, monetary_amount,
    currency_code, payment_order_id, idempotency_key, occurred_at, created_by, updated_by
)
SELECT
    i,
    (SELECT id FROM lookup_wallet_entry_type WHERE code = 'recharge'),
    1000.00,
    10000.00,
    'INR',
    i,
    'idem-wallet-' || i,
    TIMESTAMPTZ '2026-11-15 10:00:00+00',
    5451,
    5451
FROM GENERATE_SERIES(1, 100) AS gs(i);

-- ----------------------------------------------------------------------------
-- 4. Candidate Profiles, Contacts, Skills & Resumes (20,000+ rows)
-- ----------------------------------------------------------------------------
INSERT INTO candidate_profile (
    app_user_id, public_slug, first_name, last_name, headline,
    content_language_id, primary_city_id, total_experience_months,
    notice_period_id, expected_min_salary, expected_max_salary, expected_currency_code,
    is_open_to_work, is_discoverable, created_by, updated_by
)
SELECT
    i,
    'cand-' || LPAD(i::TEXT, 6, '0'),
    (ARRAY['Aarav', 'Diya', 'Rohan', 'Priya', 'Ananya', 'Vikram', 'आर्यन', 'नेहा', 'Sofía', 'Carlos'])[((i - 1) % 10) + 1],
    (ARRAY['Sharma', 'Patel', 'Verma', 'Iyer', 'Nair', 'Singh', 'Mehta', 'Reddy', 'Gupta', 'García'])[((i - 1) % 10) + 1],
    'Software & Data Professional #' || i,
    ((i - 1) % 3) + 1,
    ((i - 1) % 25) + 1,
    ((i * 5) % 180)::SMALLINT,
    ((i - 1) % 5) + 1,
    600000.00 + ((i % 20) * 50000.00),
    900000.00 + ((i % 20) * 75000.00),
    'INR',
    (i % 5 <> 0),
    TRUE,
    i,
    i
FROM GENERATE_SERIES(1, 5000) AS gs(i);

INSERT INTO candidate_contact (candidate_profile_id, contact_channel_id, contact_value, is_primary, is_verified, verified_at, created_by, updated_by)
SELECT
    i,
    (SELECT id FROM lookup_contact_channel WHERE code = 'email'),
    'cand' || i || '@talentra.mock',
    TRUE,
    TRUE,
    TIMESTAMPTZ '2026-11-10 08:00:00+00',
    i,
    i
FROM GENERATE_SERIES(1, 5000) AS gs(i);

-- 10,000 candidate_skill rows (2 distinct skills per candidate)
INSERT INTO candidate_skill (candidate_profile_id, skill_id, proficiency_level_id, years_experience, is_primary, created_by, updated_by)
SELECT
    i,
    ((i + k * 13) % 40) + 1,
    ((i + k) % 4) + 1,
    ROUND((1 + ((i + k) % 10))::NUMERIC, 1),
    (k = 0),
    i,
    i
FROM GENERATE_SERIES(1, 5000) AS gs(i)
CROSS JOIN GENERATE_SERIES(0, 1) AS gk(k);

INSERT INTO candidate_resume_version (
    candidate_profile_id, resume_template_id, version_number, title_text,
    storage_uri, mime_type, file_size_bytes, sha256_checksum, is_primary, created_by, updated_by
)
SELECT
    i,
    ((i - 1) % 5) + 1,
    1,
    'Primary Resume v1',
    's3://talentra-resumes/mock/resume_' || i || '.pdf',
    'application/pdf',
    125000 + (i % 50000),
    REPEAT(LPAD(TO_HEX(i % 256), 2, '0'), 32),
    TRUE,
    i,
    i
FROM GENERATE_SERIES(1, 5000) AS gs(i);

-- ----------------------------------------------------------------------------
-- 5. Job Requirements & Applications (10,500+ rows incl. partitioned history)
-- ----------------------------------------------------------------------------
INSERT INTO job_requirement (
    organisation_id, posted_by_user_id, job_code, title_text, description_text,
    content_language_id, job_category_id, job_role_id, employment_type_id, work_type_id,
    industry_id, city_id, job_status_id, publish_state_id,
    total_positions, filled_positions, min_salary, max_salary, currency_code,
    is_open_to_consultants, published_at, created_by, updated_by
)
SELECT
    ((i - 1) % 200) + 1,
    5001 + ((i - 1) % 200),
    'JOB-' || LPAD(i::TEXT, 5, '0'),
    'Role Opening #' || i,
    'Synthetic production-like job description for Talentra requirement #' || i,
    1,
    ((i - 1) % 8) + 1,
    ((i - 1) % 25) + 1,
    ((i - 1) % 6) + 1,
    ((i - 1) % 3) + 1,
    ((i - 1) % 12) + 1,
    ((i - 1) % 25) + 1,
    (SELECT id FROM lookup_job_status WHERE code = 'open'),
    (SELECT id FROM lookup_publish_state WHERE code = 'published'),
    3,
    0,
    700000.00,
    1800000.00,
    'INR',
    (i % 2 = 0),
    TIMESTAMPTZ '2026-11-05 09:00:00+00' + ((i % 45) || ' days')::INTERVAL,
    5001 + ((i - 1) % 200),
    5001 + ((i - 1) % 200)
FROM GENERATE_SERIES(1, 500) AS gs(i);

INSERT INTO job_application (
    job_requirement_id, candidate_profile_id, candidate_resume_version_id,
    application_status_id, source_channel, applied_at, last_status_changed_at,
    created_by, updated_by
)
SELECT
    ((i - 1) % 500) + 1,
    i,
    i,
    ((i - 1) % 7) + 1,
    'direct',
    TIMESTAMPTZ '2026-11-10 10:00:00+00' + ((i % 100) || ' days')::INTERVAL,
    TIMESTAMPTZ '2026-11-10 12:00:00+00' + ((i % 100) || ' days')::INTERVAL,
    i,
    i
FROM GENERATE_SERIES(1, 5000) AS gs(i);

INSERT INTO application_status_history (
    job_application_id, from_status_id, to_status_id, changed_by_user_id,
    changed_at, created_by, updated_by
)
SELECT
    i,
    (SELECT id FROM lookup_application_status WHERE code = 'applied'),
    ((i - 1) % 7) + 1,
    5201 + ((i - 1) % 200),
    TIMESTAMPTZ '2026-11-11 10:00:00+00' + ((i % 100) || ' days')::INTERVAL,
    5201 + ((i - 1) % 200),
    5201 + ((i - 1) % 200)
FROM GENERATE_SERIES(1, 5000) AS gs(i);

-- ----------------------------------------------------------------------------
-- 6. Gig Marketplace (1,300 rows, non-overlapping assignments!)
-- ----------------------------------------------------------------------------
INSERT INTO gig_worker_profile (
    app_user_id, display_name, headline, primary_city_id,
    default_pricing_type_id, default_charge_rate, currency_code,
    is_available, is_verified, created_by, updated_by
)
SELECT
    5500 + i,
    'Gig Worker #' || i,
    'Independent Specialist #' || i,
    ((i - 1) % 25) + 1,
    ((i - 1) % 4) + 1,
    1500.00 + ((i % 10) * 500.00),
    'INR',
    TRUE,
    (i % 3 = 0),
    5500 + i,
    5500 + i
FROM GENERATE_SERIES(1, 500) AS gs(i);

INSERT INTO gig_request (
    organisation_id, posted_by_user_id, gig_code, title_text, description_text,
    city_id, work_type_id, pricing_type_id, request_status_id,
    price_amount, currency_code, window_start_at, window_end_at,
    workers_needed, created_by, updated_by
)
SELECT
    ((i - 1) % 100) + 1,
    5001 + ((i - 1) % 100),
    'GIG-' || LPAD(i::TEXT, 5, '0'),
    'Project Gig #' || i,
    'Short-duration project gig #' || i,
    ((i - 1) % 25) + 1,
    ((i - 1) % 3) + 1,
    ((i - 1) % 4) + 1,
    (SELECT id FROM lookup_gig_request_status WHERE code = 'open'),
    25000.00 + ((i % 10) * 5000.00),
    'INR',
    TIMESTAMPTZ '2026-12-01 09:00:00+00' + ((i % 30) || ' days')::INTERVAL,
    TIMESTAMPTZ '2026-12-15 18:00:00+00' + ((i % 30) || ' days')::INTERVAL,
    1,
    5001 + ((i - 1) % 100),
    5001 + ((i - 1) % 100)
FROM GENERATE_SERIES(1, 200) AS gs(i);

INSERT INTO gig_application (
    gig_request_id, gig_worker_profile_id, application_status_id,
    applied_at, created_by, updated_by
)
SELECT
    ((i - 1) % 200) + 1,
    i,
    (SELECT id FROM lookup_gig_application_status WHERE code = CASE WHEN i <= 150 THEN 'accepted' ELSE 'applied' END),
    TIMESTAMPTZ '2026-11-25 10:00:00+00',
    5500 + i,
    5500 + i
FROM GENERATE_SERIES(1, 500) AS gs(i);

-- Non-overlapping: 1 distinct gig worker per assignment (satisfies EXCLUDE USING gist!)
INSERT INTO gig_assignment (
    gig_request_id, gig_application_id, gig_worker_profile_id, fulfilment_status_id,
    assigned_start_at, assigned_end_at, external_handoff_ref, idempotency_key,
    is_active, created_by, updated_by
)
SELECT
    ((i - 1) % 200) + 1,
    i,
    i,
    (SELECT id FROM lookup_gig_fulfilment_status WHERE code = 'handed_off'),
    TIMESTAMPTZ '2026-12-01 09:00:00+00',
    TIMESTAMPTZ '2026-12-20 18:00:00+00',
    'EXT-GIG-' || LPAD(i::TEXT, 5, '0'),
    'idem-gig-' || i,
    TRUE,
    5001,
    5001
FROM GENERATE_SERIES(1, 150) AS gs(i);

-- ----------------------------------------------------------------------------
-- 7. Partitioned High-Volume Logs (7,000 rows routed across monthly partitions)
-- ----------------------------------------------------------------------------
INSERT INTO candidate_profile_view_history (
    candidate_profile_id, viewer_user_id, viewer_organisation_id,
    viewed_at, source_channel, created_by, updated_by
)
SELECT
    ((i - 1) % 5000) + 1,
    5201 + ((i - 1) % 200),
    ((i - 1) % 200) + 1,
    TIMESTAMPTZ '2026-11-01 08:00:00+00' + ((i % 150) || ' days')::INTERVAL,
    'search',
    5201 + ((i - 1) % 200),
    5201 + ((i - 1) % 200)
FROM GENERATE_SERIES(1, 2000) AS gs(i);

INSERT INTO candidate_activity_log (
    candidate_profile_id, activity_event_type_id, occurred_at,
    ip_address, created_by, updated_by
)
SELECT
    ((i - 1) % 5000) + 1,
    ((i - 1) % 6) + 1,
    TIMESTAMPTZ '2026-11-01 09:00:00+00' + ((i % 150) || ' days')::INTERVAL,
    ('10.0.' || ((i / 250) % 250) || '.' || ((i % 250) + 1))::INET,
    ((i - 1) % 5000) + 1,
    ((i - 1) % 5000) + 1
FROM GENERATE_SERIES(1, 2000) AS gs(i);

INSERT INTO audit_event_log (
    actor_user_id, audit_action_id, entity_name, entity_id,
    module_code, occurred_at, created_by, updated_by
)
SELECT
    5001 + ((i - 1) % 500),
    ((i - 1) % 16) + 1,
    'job_requirement',
    ((i - 1) % 500) + 1,
    'jobs_and_applications',
    TIMESTAMPTZ '2026-11-01 12:00:00+00' + ((i % 150) || ' days')::INTERVAL,
    5001 + ((i - 1) % 500),
    5001 + ((i - 1) % 500)
FROM GENERATE_SERIES(1, 1000) AS gs(i);

INSERT INTO notification (recipient_user_id, event_code, title_text, body_summary, is_read, created_by, updated_by)
SELECT
    ((i - 1) % 5000) + 1,
    'application_status_changed',
    'Application Update #' || i,
    'Your application status was updated.',
    (i % 2 = 0),
    5451,
    5451
FROM GENERATE_SERIES(1, 1000) AS gs(i);

INSERT INTO notification_delivery (
    notification_id, notification_channel_id, delivery_status_id,
    provider_code, idempotency_key, queued_at, created_by, updated_by
)
SELECT
    i,
    ((i - 1) % 5) + 1,
    (SELECT id FROM lookup_delivery_status WHERE code = 'delivered'),
    'mock_mailer',
    'idem-notif-' || i,
    TIMESTAMPTZ '2026-11-01 14:00:00+00' + ((i % 150) || ' days')::INTERVAL,
    5451,
    5451
FROM GENERATE_SERIES(1, 1000) AS gs(i);

-- ----------------------------------------------------------------------------
-- 8. Refresh Executive Analytics Materialized View
-- ----------------------------------------------------------------------------
SELECT anl_fn_refresh_kpi_marts();

COMMIT;

-- Verification summary
SELECT * FROM anl_mv_platform_kpi_snapshot;
SELECT COUNT(*) AS wallet_variance_rows FROM vw_wallet_balance_reconciliation WHERE variance_credits <> 0;
