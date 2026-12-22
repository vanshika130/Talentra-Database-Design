#!/bin/sh
set -eu

run_sql() {
  echo "[talentra-init] Running $1"
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" -f "$1"
}

# Bootstrap
run_sql /opt/talentra/db/00_bootstrap/00_extensions_and_helpers.sql

# Master Data (DDL + Baseline Seed)
run_sql /opt/talentra/db/01_master_data/01_reference_tables.sql
run_sql /opt/talentra/db/01_master_data/02_baseline_seed.sql

# Module 1: Profile
run_sql /opt/talentra/db/02_modules/01_profile/01_tables.sql
run_sql /opt/talentra/db/02_modules/01_profile/02_partitions_and_views.sql

# Module 2: Jobs and Applications
run_sql /opt/talentra/db/02_modules/02_jobs_and_applications/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/02_jobs_and_applications/02_tables.sql
run_sql /opt/talentra/db/02_modules/02_jobs_and_applications/03_partitions_and_views.sql

# Module 3: Administration + Cross-Module FK Links
run_sql /opt/talentra/db/02_modules/03_administration/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/03_administration/02_tables.sql
run_sql /opt/talentra/db/02_modules/03_administration/03_partitions_and_views.sql

# Module 4: Organisation and Account + Hierarchy & Recruiter Mapping Links
run_sql /opt/talentra/db/02_modules/04_organisation_and_account/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/04_organisation_and_account/02_tables.sql
run_sql /opt/talentra/db/02_modules/04_organisation_and_account/03_views_and_helpers.sql

# Module 5: Gig Marketplace (Separate Subsystem + Non-Overlapping Assignment Guard)
run_sql /opt/talentra/db/02_modules/05_gig_marketplace/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/05_gig_marketplace/02_tables.sql
run_sql /opt/talentra/db/02_modules/05_gig_marketplace/03_views_and_helpers.sql

# Module 6: Licences, Seats, Devices and Sessions (Rule Group 9 + Concurrency Lock)
run_sql /opt/talentra/db/02_modules/06_licences_devices_sessions/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/06_licences_devices_sessions/02_tables.sql
run_sql /opt/talentra/db/02_modules/06_licences_devices_sessions/03_partitions_and_concurrency.sql

# Module 7: Sourcing and Consultant Requests (Consultant Openness & Block Guards)
run_sql /opt/talentra/db/02_modules/07_sourcing_and_consultants/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/07_sourcing_and_consultants/02_tables.sql
run_sql /opt/talentra/db/02_modules/07_sourcing_and_consultants/03_views_and_helpers.sql

# Module 8: Subscriptions, Wallet, Payments & Download History (Rule Group 10)
run_sql /opt/talentra/db/02_modules/08_subscriptions_wallet_payments/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/08_subscriptions_wallet_payments/02_tables.sql
run_sql /opt/talentra/db/02_modules/08_subscriptions_wallet_payments/03_partitions_and_views.sql

# Module 9: Notifications, Preferences and Community (B57/B73 High-Volume Partitions)
run_sql /opt/talentra/db/02_modules/09_notifications_and_community/01_lookups_and_seed.sql
run_sql /opt/talentra/db/02_modules/09_notifications_and_community/02_tables.sql
run_sql /opt/talentra/db/02_modules/09_notifications_and_community/03_partitions_and_views.sql

# Module 10: Analytics Layer and Reporting Marts (Star Schema + SCD2 + Materialized View)
run_sql /opt/talentra/db/02_modules/10_analytics_marts/01_star_schema_dimensions.sql
run_sql /opt/talentra/db/02_modules/10_analytics_marts/02_star_schema_facts_and_aggregates.sql
run_sql /opt/talentra/db/02_modules/10_analytics_marts/03_refresh_views_and_helpers.sql

# Final Cross-Module Integration Pass (all late-bound FKs + FK audit view)
run_sql /opt/talentra/db/02_modules/99_cross_module_integration/01_foreign_keys_and_links.sql

echo "[talentra-init] All 11 Talentra modules & cross-module links initialized successfully."
