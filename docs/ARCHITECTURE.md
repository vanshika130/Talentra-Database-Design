# Talentra Database — Architecture & Design Decisions

## 1. Engine Selection
- **PostgreSQL 16 (`postgres:16-alpine`)**
- Chosen for native declarative partitioning (`RANGE`), strong `CHECK` / partial unique index support, `TIMESTAMPTZ` UTC handling, `INET` / `JSONB` types, and predictable OLTP query planning at 10M+ candidate scale.

## 2. Surrogate Primary Key Strategy
- Every entity uses **`BIGINT GENERATED ALWAYS AS IDENTITY`** named `id`.
- **Why BIGINT over UUID:** Smaller B-tree index footprint (8 bytes vs 16 bytes), sequential inserts avoiding page fragmentation, and higher buffer cache hit ratio at 10M candidates / 100M applications.
- Natural keys (e.g., `account_email`, `iso_alpha2`, `source_legacy_ref`, `public_slug`, `referral_code`) are enforced via `UNIQUE` constraints (`uq_*`).

## 3. Layered Enterprise Schema Layout
1. **`db/00_bootstrap/`**: Extensions (`pgcrypto`) and shared trigger guards (`fn_set_updated_at`, `fn_enforce_append_only`).
2. **`db/01_master_data/`**: DDL separated cleanly from seed DML (`01_reference_tables.sql` vs `02_baseline_seed.sql`). Covers every item in the PDF's Master Data module: `city`, `state`, `country`, `skill`, `qualification`, `industry`, `job_role`, `employment_type`, `work_type`, `language`, `ui_label`, `ui_translation`, and 10 `lookup_*` enumeration tables.
3. **`db/02_modules/01_profile/`**: Core Profile module (17 tables) + monthly `RANGE`-partitioned append-only history tables + `vw_candidate_profile_summary`.
4. **`db/03_queries/`**: Operational verification, partition-pruning `EXPLAIN` queries, and recruiter search examples.

## 4. Partitioning Strategy
| Parent Table | Partition Type | Key | Initial Range | Retention Strategy |
|---|---|---|---|---|
| `candidate_profile_view_history` | `RANGE` (monthly) | `viewed_at` | `2026_11` – `2027_06` + `DEFAULT` | `DETACH PARTITION` / archive old monthly partitions in O(1) without table bloat |
| `candidate_activity_log` | `RANGE` (monthly) | `occurred_at` | `2026_11` – `2027_06` + `DEFAULT` | `DETACH PARTITION` / archive old monthly partitions per candidate retention policy |

## 5. Planned Next Modules (Phase 1–3)
- `db/02_modules/02_jobs_and_applications/`
- `db/02_modules/03_administration/` (replaces `app_user` anchor stub)
- `db/02_modules/04_organisation/` (replaces `organisation` anchor stub)
- `db/02_modules/05_gig_marketplace/`
- `db/02_modules/06_licences_devices_sessions/`
- `db/02_modules/07_sourcing_and_consultants/`
- `db/02_modules/08_subscriptions_wallet_payments/`
- `db/02_modules/09_notifications_and_community/`
- `db/02_modules/10_analytics_marts/`

## 6. Jobs and Applications Partitioning Trade-Off
- **`job_application`** is intentionally **non-partitioned** so PostgreSQL enforces a global `UNIQUE (job_requirement_id, candidate_profile_id)` constraint without forcing `applied_at` into the uniqueness key (which would otherwise allow duplicate applications in different months).
- **`application_status_history`** and **`candidate_job_search_history`** are **monthly `RANGE`-partitioned** append-only tables (`part_<table>_YYYY_MM` + `DEFAULT`), giving fast time-window pruning and instant O(1) partition archival/detachment at 100M+ scale.

## 7. Gig Marketplace: Separate Subsystem vs Shared Job Model Justification
- **Decision:** Gig Marketplace sits in a **separate subsystem** (`db/02_modules/05_gig_marketplace/`) rather than overloading `job_requirement` / `job_application` / `candidate_profile`.
- **Why (Section 2 requirements):**
  1. Gig workers maintain distinct profiles (`gig_worker_profile`) with availability windows, service offerings, and charge rates.
  2. Gig applications are strictly **one-way** (no bidirectional bidding) with fixed/rate-based pricing windows.
  3. Post-acceptance fulfilment runs in an external system (`external_handoff_ref`, `reconciled_at`), and earnings (`gig_earnings_snapshot`) are an external integration boundary.
  4. Enables the strict database-level **`EXCLUDE USING gist` non-overlapping window constraint** (`excl_gig_assignment_no_overlap`) on `gig_assignment` (Backlog B35) without complicating permanent hiring tables.
- **Cross-module links retained:** Shared `app_user`, `organisation`, `city`, `skill`, `work_type`, `language`, `lookup_proficiency_level`, and an optional FK from `gig_worker_profile.candidate_profile_id` → `candidate_profile.id` so dual-role users keep clean reporting integrity.
- **Reporting trade-off:** Combined permanent + gig demand reporting joins `vw_job_pipeline_summary` and `vw_gig_marketplace_summary` in the Analytics Layer rather than forcing sparse nullable columns onto OLTP tables.

## 8. Final Cross-Module Referential Integrity Pass (`99_cross_module_integration`)
After all 11 modules are created, `db/02_modules/99_cross_module_integration/01_foreign_keys_and_links.sql` closes every late-bound cross-module link so zero dangling soft references remain for core workflows:
- **Analytics → OLTP:** `anl_dim_organisation.account_id → account.id`, `anl_dim_job_requirement.source_organisation_id → organisation.id`
- **Wallet Ledger → Credit-Consuming Entities:** `job_requirement_id`, `outreach_batch_id`, `candidate_profile_id`
- **Applications → Attribution Sources:** `sourcing_request_id`, `candidate_referral_id`
- **Licences → Active Subscription:** `licence.current_subscription_id → subscription.id`
- **Invoices → Legal Entity & Tax ID:** `organisation_id`, `organisation_tax_identifier_id`
- **Notifications → Workflow Context:** `job_requirement_id`, `job_application_id`, `gig_request_id`, `sourcing_request_id`, `support_ticket_id`
- **Support Tickets → Account/Organisation:** `account_id`, `organisation_id`
- **Gig Requests → Wallet Posting Fee:** `wallet_ledger_entry_id`
- **Live Audit View:** `vw_cross_module_fk_inventory` lists every enforced foreign key in PostgreSQL (verified by `db/03_queries/cross_module_fk_audit.sql`).

*Documented polymorphic exceptions:* `audit_event_log.entity_id`, `social_share_event.entity_id`, and `notification.reference_entity_id` remain polymorphic metadata fields alongside typed FKs where applicable.
