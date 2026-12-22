# Section 5 Data Standards Compliance Register

| Rule Group | Complies | Implementation Details / Deviations |
|---|---|---|
| **1: Naming conventions** | Yes | `snake_case`, singular table names, PK = `id`, FK = `<table_name>_id`, indexes `idx_*`, unique constraints `uq_*`, partitions `part_*`, views `vw_*`. |
| **Reserved keyword check** | Yes | Avoided `user` (used `app_user`), `role` (used `role_name`), `type` (used `*_type_id`). Checked against PostgreSQL and MySQL reserved words. |
| **2: Keys and constraints** | Yes | Surrogate `BIGINT GENERATED ALWAYS AS IDENTITY` PKs; explicit `ON UPDATE` / `ON DELETE` on all FKs; `CHECK` constraints on date ranges, salaries, percentages, coordinates, lowercase emails, and ongoing/current flags. |
| **3: Standard domains** | Yes | UTF-8 end-to-end, `VARCHAR(150)` person names, `VARCHAR(254)` lowercase emails, `NUMERIC` for money/grades/percentages (never float) paired with ISO `CHAR(3)` currency codes, `TIMESTAMPTZ` in UTC, lookup tables for all enums, `NOT NULL` booleans with defaults. |
| **4: Audit and lifecycle** | Yes | `created_at`, `created_by`, `updated_at`, `updated_by` on business tables; `deleted_at` soft-delete on mutable entities; `fn_enforce_append_only()` triggers blocking `UPDATE`/`DELETE` on history/log tables. |
| **5: Nullability & unknown values** | Yes | `NULL` represents unknown/undisclosed; no sentinel `0`, `'NA'`, or `''`. |
| **6: Sensitive data classification** | Yes | Tagged via SQL `COMMENT ON COLUMN` as `[Public]`, `[Internal]`, `[Personal]`, or `[Sensitive]`. |
| **7: Multilingual data** | Yes | UTF-8 + `ui_label` / `ui_translation` tables + `content_language_id` on user-entered text. |
| **8: Naming of physical objects** | Yes | Monthly partitions prefixed `part_<table>_YYYY_MM`; views prefixed `vw_*`. |
| **9: Licensing, devices, sessions** | **Yes** | `licence` enforces `max_users > 0` and `max_devices_per_user > 0` via CHECK; `fn_register_session_with_limit()` uses `SELECT ... FOR UPDATE` on `app_user` to prevent concurrent logins exceeding limits and logs breaches to `audit_event_log`; revocations are append-only in `device_session_revocation_event`. |
| **10: Money, subscriptions, history** | **Yes** | `wallet_ledger_entry` and `payment_ledger_entry` are append-only (corrections reference `reversal_of_entry_id`); `subscription` enforces non-overlapping periods per licence via `EXCLUDE USING gist`; `profile_download_history` is monthly `RANGE`-partitioned and append-only with actor, subject, timestamp, and credit deduction. |
