# Talentra Database — Enterprise PostgreSQL 16 Repository

Production-ready PostgreSQL schema, Docker setup, partitioning strategy, compliance documentation, and unified ER diagram for **Talentra** (Northbridge Workforce Systems — Database Design Hackathon).

## Enterprise Folder Structure

```text
Talentra database/
├── .env.example                            # Environment variable template
├── .gitignore                              # Excludes secrets, dumps, logs, editor files
├── Makefile                                # Standard ops shortcuts (up, down, reset, psql, verify)
├── docker-compose.yml                      # PostgreSQL 16 (UTF-8, UTC, healthcheck, tuned memory)
├── README.md                               # Project overview & quick start
├── scripts/
│   └── init_db.sh                          # Ordered container bootstrap runner
├── db/
│   ├── 00_bootstrap/
│   │   └── 00_extensions_and_helpers.sql   # pgcrypto + updated_at & append-only guard triggers
│   ├── 01_master_data/                     # Master Data module (DDL separated from Seed DML)
│   │   ├── 01_reference_tables.sql         # 22 reference/lookup tables + Phase 2 anchor stubs
│   │   └── 02_baseline_seed.sql            # Initial lookup seed rows
│   ├── 02_modules/
│   │   ├── 01_profile/                     # Module 1: Profile (Common Module - Phase 1)
│   │       ├── 01_tables.sql               # 17 core Profile tables, FKs, CHECKs, indexes, PII comments
│   │       └── 02_partitions_and_views.sql # Monthly RANGE partitions, helper fn, summary view
│   │   ├── 02_jobs_and_applications/       # Module 2: Jobs and Applications (Common - Phase 1)
│   │   │   ├── 01_lookups_and_seed.sql     # 8 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql               # 13 core tables (jobs, questionnaires, apps, interviews, offers, joins)
│   │   │   └── 03_partitions_and_views.sql # 2 monthly RANGE partitions + 2 pipeline/tracker views
│   │   ├── 03_administration/              # Module 3: Administration (Phase 2) + Cross-Module FKs
│   │   │   ├── 01_lookups_and_seed.sql     # 7 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql               # 9 RBAC/security tables + app_user & shortlist FK upgrades
│   │   │   └── 03_partitions_and_views.sql # Audit & error partitions + blocking fn + RBAC/discovery views
│   │   ├── 04_organisation_and_account/    # Module 4: Organisation & Account (Phase 2)
│   │   │   ├── 01_lookups_and_seed.sql     # 5 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql               # 6 core tables + org hierarchy upgrade + recruiter mapping
│   │   │   └── 03_views_and_helpers.sql    # Recursive hierarchy & recruiter access fn/views
│   │   ├── 05_gig_marketplace/             # Module 5: Gig Marketplace (Separate Subsystem)
│   │   │   ├── 01_lookups_and_seed.sql     # 6 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql               # 10 tables + btree_gist non-overlap constraint (B35)
│   │   │   └── 03_views_and_helpers.sql    # Marketplace summary & worker reputation views
│   │   ├── 06_licences_devices_sessions/   # Module 6: Licences, Seats, Devices & Sessions (Rule Group 9)
│   │   │   ├── 01_lookups_and_seed.sql     # 5 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql               # 4 core/audit tables + user_session FK upgrades
│   │   │   └── 03_partitions_and_concurrency.sql # login_attempt partitions + FOR UPDATE limit fn + views
│   │   ├── 07_sourcing_and_consultants/    # Module 7: Sourcing & Consultant Requests (B46)
│   │   │   ├── 01_lookups_and_seed.sql     # 3 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql               # 5 tables + consultant-open & block-guard triggers
│   │   │   └── 03_views_and_helpers.sql    # Consultant-open & outreach performance views
│   │   ├── 08_subscriptions_wallet_payments/ # Module 8: Subscriptions, Wallet, Payments & Downloads (Rule 10)
│   │   │   ├── 01_lookups_and_seed.sql       # 6 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql                 # 9 core/ledger tables + non-overlapping subscription constraint
│   │   │   └── 03_partitions_and_views.sql   # profile_download_history partitions + reconciliation views
│   │   ├── 09_notifications_and_community/   # Module 9: Notifications, Preferences & Community (B57/B73)
│   │   │   ├── 01_lookups_and_seed.sql       # 6 enum lookup tables + baseline seed rows
│   │   │   ├── 02_tables.sql                 # 10 tables (prefs, notifications, community, tickets, FAQs, referrals)
│   │   │   └── 03_partitions_and_views.sql   # notification_delivery & social_share_event partitions + views
│   │   ├── 10_analytics_marts/               # Module 10: Analytics Layer & Reporting Marts (Star Schema)
│   │   │   ├── 01_star_schema_dimensions.sql # 6 dimensions (anl_dim_*, SCD Type 2, calendar 2026-2027)
│   │   │   ├── 02_star_schema_facts_and_aggregates.sql # 4 facts + 2 daily aggregates (anl_fact_*, anl_agg_*)
│   │   │   └── 03_refresh_views_and_helpers.sql # Executive KPI materialized view + refresh fn
│   │   └── 99_cross_module_integration/      # Late-bound cross-module FKs & FK audit view
│   │       └── 01_foreign_keys_and_links.sql # 18 formal cross-module FKs + vw_cross_module_fk_inventory
│   └── 03_queries/
│       ├── profile_verification_and_search.sql           # Profile partition checks, EXPLAIN plans, search
│       ├── jobs_applications_verification.sql            # Pipeline funnel, consultant filter, EXPLAIN plans
│       ├── administration_verification.sql               # RBAC matrix, block helper, audit EXPLAIN plans
│       ├── organisation_account_verification.sql         # Org tree, recruiter scope, tax verification checks
│       ├── gig_marketplace_verification.sql              # Overlap constraint check, earnings & reputation
│       ├── licences_devices_sessions_verification.sql    # Seat utilization, active sessions, login EXPLAIN
│       ├── sourcing_consultants_verification.sql         # Trigger checks, open requests, outreach funnel
│       ├── subscriptions_wallet_payments_verification.sql # Subscription constraint, wallet reconciliation
│       ├── notifications_community_verification.sql      # Delivery summary, engagement, EXPLAIN plans
│       ├── analytics_marts_verification.sql              # KPI refresh, calendar range, funnel trend
│       └── cross_module_fk_audit.sql                     # Full enforced FK map & unlinked *_id detector
├── diagrams/
│   ├── talentra_full_erd.dbml                    # UNIFIED ER diagram (ALL 175 tables & ALL FK links)
│   ├── profile_module.dbml                       # Profile module-focused DBML
│   ├── jobs_applications_module.dbml             # Jobs & Applications module-focused DBML
│   ├── administration_module.dbml                # Administration module-focused DBML
│   ├── organisation_account_module.dbml          # Organisation & Account module-focused DBML
│   ├── gig_marketplace_module.dbml               # Gig Marketplace module-focused DBML
│   ├── licences_devices_sessions_module.dbml     # Licences & Devices module-focused DBML
│   ├── sourcing_consultants_module.dbml          # Sourcing & Consultants module-focused DBML
│   ├── subscriptions_wallet_payments_module.dbml # Subscriptions, Wallet & Payments DBML
│   ├── notifications_community_module.dbml       # Notifications, Preferences & Community DBML
│   └── analytics_marts_module.dbml               # Analytics Star Schema DBML
└── docs/
    ├── ARCHITECTURE.md                     # Engine, PK strategy, partitioning & roadmap
    ├── DATA_STANDARDS_COMPLIANCE.md        # Section 5 Rule Groups 1–10 compliance register
    └── DATA_DICTIONARY.md                  # Full table catalog, lifecycle & PII tags
```

## Quick Start (Docker Desktop)

```powershell
# Start PostgreSQL container
docker compose up -d

# Check container status
docker compose ps

# Connect with psql
docker exec -it talentra-postgres psql -U talentra_admin -d talentra
```

> **Note:** On an existing Docker volume (`talentra_pgdata`), PostgreSQL skips `/docker-entrypoint-initdb.d/`. To test a clean rebuild using the new `scripts/init_db.sh` layout, run `docker compose down -v && docker compose up -d`.

## ER Diagram (All Tables & Connections in One View)

Copy the contents of [`diagrams/talentra_full_erd.dbml`](diagrams/talentra_full_erd.dbml) and paste it into **[dbdiagram.io](https://dbdiagram.io)**. It includes all **43 logical base tables** and every foreign key connection color-coded by layer:
- **Gray:** Cross-Module Anchors (`app_user`, `organisation`)
- **Blue:** Master Data Core (`city`, `state`, `country`, `skill`, `qualification`, `industry`, `job_role`, `employment_type`, `work_type`, `language`, `ui_label`, `ui_translation`)
- **Teal:** Enumeration Lookups (`lookup_*`)
- **Purple:** Profile Core (`candidate_profile`, contacts, address, education, experience, skills, languages, completion)
- **Gold:** Profile Assets & Growth (resumes, projects, assessments, courses, referrals)
- **Red:** Append-Only History & Partitioned Tables (`candidate_shortlist_history`, `candidate_profile_view_history`, `candidate_activity_log`)

## Documentation Index

- [Architecture & Partitioning](docs/ARCHITECTURE.md)
- [Section 5 Data Standards Compliance](docs/DATA_STANDARDS_COMPLIANCE.md)
- [Data Dictionary (43 Tables)](docs/DATA_DICTIONARY.md)
