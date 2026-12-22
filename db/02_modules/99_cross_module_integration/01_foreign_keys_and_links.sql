-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/99_cross_module_integration/01_foreign_keys_and_links.sql
-- Purpose: Final cross-module referential integrity pass wiring remaining
--          soft/missing cross-module relationships after all 11 modules exist.
-- Standards: Section 5 (Rule Groups 1, 2, 4, 8)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. Analytics Dimensions -> OLTP Core Links
-- ----------------------------------------------------------------------------
ALTER TABLE anl_dim_organisation
    ADD CONSTRAINT fk_anl_dim_org_account
    FOREIGN KEY (account_id) REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE anl_dim_job_requirement
    ADD CONSTRAINT fk_anl_dim_job_source_org
    FOREIGN KEY (source_organisation_id) REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_anl_dim_org_account_id ON anl_dim_organisation (account_id) WHERE account_id IS NOT NULL;
CREATE INDEX idx_anl_dim_job_source_org_id ON anl_dim_job_requirement (source_organisation_id);

-- ----------------------------------------------------------------------------
-- 2. Wallet Ledger -> Typed Business Entity Links (Credits consumed for
--    job postings, bulk outreach batches, and candidate profile downloads)
-- ----------------------------------------------------------------------------
ALTER TABLE wallet_ledger_entry
    ADD COLUMN job_requirement_id   BIGINT REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN outreach_batch_id    BIGINT REFERENCES outreach_batch(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN candidate_profile_id BIGINT REFERENCES candidate_profile(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_wallet_ledger_job_req_id ON wallet_ledger_entry (job_requirement_id) WHERE job_requirement_id IS NOT NULL;
CREATE INDEX idx_wallet_ledger_outreach_batch_id ON wallet_ledger_entry (outreach_batch_id) WHERE outreach_batch_id IS NOT NULL;
CREATE INDEX idx_wallet_ledger_candidate_id ON wallet_ledger_entry (candidate_profile_id) WHERE candidate_profile_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 3. Jobs & Applications -> Sourcing Requests & Referrals Attribution
-- ----------------------------------------------------------------------------
ALTER TABLE job_application
    ADD COLUMN sourcing_request_id   BIGINT REFERENCES sourcing_request(id) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD COLUMN candidate_referral_id BIGINT REFERENCES candidate_referral(id) ON UPDATE CASCADE ON DELETE SET NULL;

CREATE INDEX idx_job_application_sourcing_req_id ON job_application (sourcing_request_id) WHERE sourcing_request_id IS NOT NULL;
CREATE INDEX idx_job_application_referral_id ON job_application (candidate_referral_id) WHERE candidate_referral_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 4. Licences -> Active Subscription Quick Lookup
-- ----------------------------------------------------------------------------
ALTER TABLE licence
    ADD COLUMN current_subscription_id BIGINT REFERENCES subscription(id) ON UPDATE CASCADE ON DELETE SET NULL;

CREATE INDEX idx_licence_current_sub_id ON licence (current_subscription_id) WHERE current_subscription_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 5. Invoices -> Billed Legal Organisation & Tax Identifier
-- ----------------------------------------------------------------------------
ALTER TABLE invoice
    ADD COLUMN organisation_id                BIGINT REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    ADD COLUMN organisation_tax_identifier_id BIGINT REFERENCES organisation_tax_identifier(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_invoice_organisation_id ON invoice (organisation_id) WHERE organisation_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 6. Notifications -> Typed Cross-Module Context Links
-- ----------------------------------------------------------------------------
ALTER TABLE notification
    ADD COLUMN job_requirement_id  BIGINT REFERENCES job_requirement(id) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD COLUMN job_application_id  BIGINT REFERENCES job_application(id) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD COLUMN gig_request_id      BIGINT REFERENCES gig_request(id) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD COLUMN sourcing_request_id BIGINT REFERENCES sourcing_request(id) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD COLUMN support_ticket_id   BIGINT REFERENCES support_ticket(id) ON UPDATE CASCADE ON DELETE SET NULL;

-- ----------------------------------------------------------------------------
-- 7. Support Tickets -> Affected Account & Organisation
-- ----------------------------------------------------------------------------
ALTER TABLE support_ticket
    ADD COLUMN account_id      BIGINT REFERENCES account(id) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD COLUMN organisation_id BIGINT REFERENCES organisation(id) ON UPDATE CASCADE ON DELETE SET NULL;

CREATE INDEX idx_support_ticket_account_id ON support_ticket (account_id) WHERE account_id IS NOT NULL;
CREATE INDEX idx_support_ticket_org_id ON support_ticket (organisation_id) WHERE organisation_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 8. Gig Requests -> Optional Wallet Posting Fee Ledger Link
-- ----------------------------------------------------------------------------
ALTER TABLE gig_request
    ADD COLUMN wallet_ledger_entry_id BIGINT REFERENCES wallet_ledger_entry(id) ON UPDATE CASCADE ON DELETE RESTRICT;

CREATE INDEX idx_gig_request_wallet_entry_id ON gig_request (wallet_ledger_entry_id) WHERE wallet_ledger_entry_id IS NOT NULL;

-- ----------------------------------------------------------------------------
-- 9. Cross-Module Foreign Key Audit View (Rule Group 8 prefix: vw_)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_cross_module_fk_inventory AS
SELECT
    con.conname AS fk_constraint_name,
    src_tbl.relname AS source_table,
    src_col.attname AS source_column,
    tgt_tbl.relname AS target_table,
    tgt_col.attname AS target_column,
    con.confupdtype AS on_update_action,
    con.confdeltype AS on_delete_action
FROM pg_constraint con
JOIN pg_class src_tbl ON src_tbl.oid = con.conrelid
JOIN pg_namespace src_ns ON src_ns.oid = src_tbl.relnamespace
JOIN pg_class tgt_tbl ON tgt_tbl.oid = con.confrelid
JOIN UNNEST(con.conkey) WITH ORDINALITY AS sk(attnum, ord) ON TRUE
JOIN UNNEST(con.confkey) WITH ORDINALITY AS tk(attnum, ord) ON tk.ord = sk.ord
JOIN pg_attribute src_col ON src_col.attrelid = src_tbl.oid AND src_col.attnum = sk.attnum
JOIN pg_attribute tgt_col ON tgt_col.attrelid = tgt_tbl.oid AND tgt_col.attnum = tk.attnum
WHERE con.contype = 'f'
  AND src_ns.nspname = 'public'
  AND src_tbl.relname NOT LIKE 'part_%'
ORDER BY src_tbl.relname, src_col.attname;
