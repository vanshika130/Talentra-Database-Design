# Talentra Data Dictionary — Implemented Tables (43 Logical Base Tables)

## Cross-Module Anchor Stubs (2 tables — Phase 2 owners)
| Table | Lifecycle | Key Classification | Owner Module |
|---|---|---|---|
| `app_user` | Soft-delete | `[Personal]` email | Administration (Phase 2) |
| `organisation` | Soft-delete | `[Internal]` legal name | Organisation (Phase 2) |

## Master Data Module (22 tables — Complete per Docket PDF)
| Table | Purpose | Lifecycle |
|---|---|---|
| `city` | Cities with optional lat/lon & source *(first item listed in PDF Section 4 & 7)* | Reference (active flag) |
| `state` | States/provinces linked to `country` | Reference (active flag) |
| `country` | Countries (ISO alpha-2, dial code, currency code) | Reference (active flag) |
| `skill` | Skills taxonomy | Reference (active flag) |
| `qualification` | Qualifications with `education_rank` | Reference (active flag) |
| `industry` | Industry verticals | Reference (active flag) |
| `job_role` | Standard job roles | Reference (active flag) |
| `employment_type` | Full-time, contract, gig, apprenticeship, etc. | Reference (active flag) |
| `work_type` | Onsite, remote, hybrid | Reference (active flag) |
| `language` | Languages (ISO 639-1) + UI support flag | Reference (active flag) |
| `ui_label` | UI string keys (never displayed raw to users) | Reference (active flag) |
| `ui_translation` | Per-language UI translations | Reference |
| `lookup_gender` | Gender enumeration lookup | Reference (active flag) |
| `lookup_proficiency_level` | Skill & language proficiency scale | Reference (active flag) |
| `lookup_notice_period` | Notice period options | Reference (active flag) |
| `lookup_contact_channel` | Email, mobile, WhatsApp | Reference (active flag) |
| `lookup_project_type` | Professional, academic, gig, open source | Reference (active flag) |
| `lookup_assessment_status` | Assessment attempt statuses | Reference (active flag) |
| `lookup_enrolment_status` | Course enrolment statuses | Reference (active flag) |
| `lookup_shortlist_action` | Shortlisted, bookmarked, removed | Reference (active flag) |
| `lookup_activity_event_type` | Login, profile update, resume events | Reference (active flag) |
| `lookup_referral_status` | Invited, registered, qualified, expired | Reference (active flag) |

## Profile Module (19 logical tables — Complete per Docket PDF)
| Table | Lifecycle | Partitioned | Key Sensitive Columns |
|---|---|---|---|
| `candidate_profile` | Soft-delete | No | `[Personal]` name, DOB, bio; `[Sensitive]` salaries |
| `candidate_contact` | Soft-delete | No | `[Personal]` email/E.164 phone |
| `candidate_address` | Soft-delete | No | `[Personal]` street address, coordinates |
| `candidate_education` | Soft-delete | No | `[Personal]` grade value |
| `candidate_work_experience` | Soft-delete | No | `[Personal]` role description |
| `candidate_skill` | Hard-delete | No | `[Internal]` / `[Public]` |
| `candidate_language` | Hard-delete | No | `[Public]` |
| `resume_template` | Soft/Active flag | No | `[Internal]` storage URI |
| `candidate_resume_version` | Soft-delete | No | `[Sensitive]` storage URI; `[Personal]` parsed text |
| `candidate_project` | Soft-delete | No | `[Public]` / `[Personal]` |
| `assessment` | Active flag | No | `[Internal]` |
| `candidate_assessment_attempt` | Hard/Retained | No | `[Personal]` scores |
| `course` | Active flag | No | `[Internal]` |
| `candidate_course_enrolment` | Hard/Retained | No | `[Personal]` progress & certificate ref |
| `candidate_profile_completion` | Derived (1:1) | No | `[Internal]` |
| `candidate_shortlist_history` | **Append-only** | No | `[Internal]` actor & note |
| `candidate_referral` | Retained | No | `[Personal]` referred email |
| `candidate_profile_view_history` | **Append-only** | **Yes (`RANGE` monthly on `viewed_at`)** | `[Internal]` viewer & org |
| `candidate_activity_log` | **Append-only** | **Yes (`RANGE` monthly on `occurred_at`)** | `[Personal]` IP address |

## Jobs and Applications Module (23 additional logical tables — Complete per Docket PDF)
### Lookups (8 tables)
| Table | Purpose |
|---|---|
| `lookup_job_category` | All 8 job categories from Section 2 (`gig_project` through `managed_remote`) |
| `lookup_job_status` | `draft`, `pending_approval`, `open`, `paused`, `filled`, `closed`, `cancelled` |
| `lookup_publish_state` | `unpublished`, `published`, `expired`, `archived` |
| `lookup_question_type` | `text`, `single_choice`, `multi_choice`, `yes_no`, `numeric` |
| `lookup_application_status` | `applied` → `under_review` → `shortlisted` → `interviewed` → `offered` → `joined` / `rejected` / `withdrawn` |
| `lookup_interview_mode` | `in_person`, `video`, `phone`, `panel`, `assignment` |
| `lookup_interview_status` | `scheduled`, `completed`, `cancelled`, `no_show`, `rescheduled` |
| `lookup_offer_status` | `draft`, `extended`, `accepted`, `declined`, `expired`, `revoked` |

### Core & Partitioned Tables (15 tables)
| Table | Lifecycle | Partitioned | Key Notes |
|---|---|---|---|
| `job_requirement` | Soft-delete | No | Positions, salary range + currency, `is_open_to_consultants`, legacy sync ref |
| `job_requirement_skill` | Hard-delete | No | Required/preferred skills per job |
| `job_requirement_qualification` | Hard-delete | No | Required/preferred qualifications per job |
| `job_questionnaire` | Soft-delete | No | Screening questionnaire attached to job |
| `job_questionnaire_question` | Hard-delete | No | Ordered screening questions with `options_json` |
| `job_application` | Soft-delete | No | Non-partitioned to enforce exact `UNIQUE(job_requirement_id, candidate_profile_id)` |
| `job_application_answer` | Hard-delete | No | Candidate answers per screening question |
| `job_shortlist` | Active flag | No | Referenced by Phase 3 Sourcing & Consultant Requests module |
| `job_interview` | Retained | No | Round tracking, times CHECK, `[Internal]` feedback |
| `job_offer` | Retained | No | `[Sensitive]` salary + currency & signed offer letter URI |
| `job_join_record` | Retained | No | 1:1 with `job_application` & `job_offer` |
| `job_rejection_record` | Retained | No | 1:1 with `job_application`; `[Internal]` notes |
| `candidate_saved_job` | Hard-delete | No | Candidate job bookmarks |
| `application_status_history` | **Append-only** | **Yes (`RANGE` monthly on `changed_at`)** | Immutable pipeline audit trail (`2026_11`–`2027_06` + `DEFAULT`) |
| `candidate_job_search_history` | **Append-only** | **Yes (`RANGE` monthly on `searched_at`)** | Candidate job search log (`2026_11`–`2027_06` + `DEFAULT`) |

## Administration Module (18 additional logical tables — Complete per Docket PDF)
### Lookups (7 tables)
| Table | Purpose |
|---|---|
| `lookup_user_status` | `pending_verification`, `active`, `suspended`, `locked`, `deactivated` |
| `lookup_credential_type` | `password`, `oauth_sso`, `api_key`, `passkey` |
| `lookup_consent_type` | Terms, privacy, data processing, marketing, job alerts, visibility |
| `lookup_identity_verification_status` | `pending`, `verified`, `failed`, `expired`, `revoked` |
| `lookup_block_target_type` | `user`, `organisation`, `candidate_profile` |
| `lookup_audit_action` | 16 auditable action codes (auth, RBAC, blocks, consents, sensitive reads) |
| `lookup_error_severity` | `debug`, `info`, `warning`, `error`, `critical` |

### Core & Partitioned Tables (11 tables)
| Table | Lifecycle | Partitioned | Key Notes |
|---|---|---|---|
| `app_role` | Active flag | No | All 9 Docket actors seeded (`super_admin`..`placement_officer`) |
| `permission` | Active flag | No | Fine-grained RBAC capabilities across modules |
| `role_permission` | Hard-delete | No | Seeded RBAC mapping matrix |
| `user_role` | Effective-dated | No | Optional `expires_at` + unique `(app_user_id, app_role_id)` |
| `user_credential` | Active flag | No | `[Sensitive]` argon2id/bcrypt hash + MFA KMS ref |
| `user_identity_verification` | Retained | No | Section 6 boundary: outcome & token only, no raw national IDs |
| `user_session` | Active/Revoked | No | `[Sensitive]` SHA-256 token hash; `[Personal]` IP |
| `user_consent_record` | Retained | No | GDPR/privacy consent version & revoke timestamp |
| `blocking_entry` | Active flag | No | Section 3 block visibility across user/candidate/org (`fn_is_candidate_blocked()`) |
| `audit_event_log` | **Append-only** | **Yes (`RANGE` monthly on `occurred_at`)** | Immutable audit trail (`2026_11`–`2027_06` + `DEFAULT`) |
| `system_error_log` | **Append-only** | **Yes (`RANGE` monthly on `occurred_at`)** | Immutable system error log (`2026_11`–`2027_06` + `DEFAULT`) |

### Cross-Module FK Links Added in Administration Pass
- `app_user.user_status_id` → `lookup_user_status.id`
- `app_user.primary_language_id` → `language.id`
- `app_user.created_by` / `updated_by` → `app_user.id`
- `candidate_shortlist_history.job_requirement_ref` → `job_requirement.id` (`fk_candidate_shortlist_job_req`)

## Organisation and Account Module (11 additional logical tables — Complete per Docket PDF)
### Lookups (5 tables)
| Table | Purpose |
|---|---|
| `lookup_account_status` | `pending`, `active`, `suspended`, `closed` |
| `lookup_organisation_type` | `employer`, `client`, `staffing_agency`, `campus_institution`, `gig_requester` |
| `lookup_org_verification_status` | `unverified`, `pending`, `verified`, `rejected`, `expired` |
| `lookup_tax_identifier_type` | `gstin`, `pan`, `cin`, `ein`, `vat`, `utr`, `company_reg_no` |
| `lookup_account_admin_role` | `primary_owner`, `billing_admin`, `user_admin` |

### Core & Audit Tables (6 tables + upgraded `organisation` anchor)
| Table | Lifecycle | Key Notes |
|---|---|---|
| `account` | Soft-delete | Top-level commercial/billing account; `[Personal]` billing email |
| `account_administrator` | Effective-dated | Account admins linked to `account` and `app_user` |
| `organisation_location` | Soft-delete | Branches/offices with optional WGS84 lat/lon |
| `organisation_tax_identifier` | Retained | `[Sensitive]` Section 6 company registration & tax verification boundary |
| `organisation_recruiter_mapping` | Effective-dated | Owning module (B34); enforces Section 3 company-scoped recruiter access (`fn_can_recruiter_access_job()`) |
| `organisation_verification_event` | **Append-only** | Immutable history of external verification outcomes |

### Cross-Module FK Links Added
- `organisation.account_id` → `account.id`
- `organisation.parent_organisation_id` → `organisation.id` (hierarchy tree via `vw_organisation_hierarchy`)
- `organisation.organisation_type_id` → `lookup_organisation_type.id`
- `organisation.industry_id` → `industry.id`
- `organisation.verification_status_id` → `lookup_org_verification_status.id`
- `organisation.content_language_id` → `language.id`

## Gig Marketplace Module (16 additional logical tables — Separate Subsystem)
### Lookups (6 tables)
| Table | Purpose |
|---|---|
| `lookup_gig_pricing_type` | `fixed`, `hourly`, `daily`, `milestone` |
| `lookup_gig_request_status` | `draft`, `open`, `paused`, `assigned`, `completed`, `cancelled`, `expired` |
| `lookup_gig_application_status` | `applied`, `under_review`, `accepted`, `rejected`, `withdrawn` |
| `lookup_gig_fulfilment_status` | `pending_handoff`, `handed_off`, `in_progress`, `completed`, `disputed`, `cancelled`, `reconciled` |
| `lookup_gig_list_type` | `favourite`, `blacklist` |
| `lookup_availability_status` | `available`, `partially_available`, `unavailable` |

### Core & Audit Tables (10 tables)
| Table | Lifecycle | Key Notes |
|---|---|---|
| `gig_worker_profile` | Soft-delete | Separate worker profile; optional FK to `candidate_profile`; `[Sensitive]` default charge rate |
| `gig_worker_service` | Active flag | Service offerings & rates per worker |
| `gig_worker_skill` | Hard-delete | Connects worker to shared `skill` & `lookup_proficiency_level` |
| `gig_worker_availability` | Retained | Explicit availability windows (`window_end_at > window_start_at`) |
| `gig_request` | Soft-delete | Short-duration gig request with window, pricing & currency |
| `gig_application` | Retained | One-way application flow (no bidirectional bidding) |
| `gig_assignment` | Active flag | External fulfilment handoff + **`EXCLUDE USING gist` non-overlapping window constraint (B35)** |
| `gig_earnings_snapshot` | **Append-only** | Section 6 external earnings boundary (estimated/total/projected + currency) |
| `gig_worker_list_entry` | Active flag | Requester favourite & blacklist management |
| `gig_rating` | Retained | Post-completion requester rating (`1.00`–`5.00`) |

## Licences, Seats, Devices and Sessions Module (10 additional logical tables — Rule Group 9 Complete)
### Lookups (5 tables)
| Table | Purpose |
|---|---|
| `lookup_licence_status` | `active`, `suspended`, `expired`, `cancelled` |
| `lookup_seat_status` | `assigned`, `released`, `revoked` |
| `lookup_device_type` | `desktop_web`, `mobile_web`, `android_app`, `ios_app`, `tablet` |
| `lookup_session_status` | `active`, `expired`, `logged_out`, `revoked` |
| `lookup_login_outcome` | `success`, `invalid_credentials`, `account_locked`, `mfa_failed`, `device_limit_exceeded`, `seat_unavailable` |

### Core, Audit & Partitioned Tables (5 tables + upgraded `user_session`)
| Table | Lifecycle | Partitioned | Key Notes |
|---|---|---|---|
| `licence` | Retained | No | Explicit `max_users > 0` & `max_devices_per_user > 0` CHECK constraints |
| `licence_seat` | Active flag | No | Unique active seat per `(licence_id, app_user_id)` |
| `user_device` | Active flag | No | Registered devices per user with unique fingerprint |
| `device_session_revocation_event` | **Append-only** | No | Immutable audit log of device/session revocations |
| `login_attempt` | **Append-only** | **Yes (`RANGE` monthly on `attempted_at`)** | Monthly partitioned login history (`2026_11`–`2027_06` + `DEFAULT`) |

### Cross-Module Links Added
- `user_session.licence_id` → `licence.id`
- `user_session.user_device_id` → `user_device.id`
- `user_session.session_status_id` → `lookup_session_status.id`
- `fn_register_session_with_limit()` locks `app_user` (`FOR UPDATE`), excludes expired/ended sessions, logs `device_limit_exceeded` to `audit_event_log`

## Sourcing and Consultant Requests Module (8 additional logical tables — Backlog B46 Complete)
### Lookups (3 tables)
| Table | Purpose |
|---|---|
| `lookup_sourcing_request_status` | `pending`, `accepted`, `declined`, `withdrawn`, `expired`, `closed` |
| `lookup_outreach_batch_status` | `draft`, `queued`, `sending`, `completed`, `failed`, `cancelled` |
| `lookup_outreach_recipient_status` | `pending`, `sent`, `delivered`, `opened`, `replied`, `bounced`, `opted_out`, `blocked`, `failed` |

### Core & Audit Tables (5 tables)
| Table | Lifecycle | Key Notes |
|---|---|---|
| `sourcing_request` | Retained | DB trigger enforces `job_requirement.is_open_to_consultants = TRUE` (Section 3 & B46) |
| `sourcing_request_decision_history` | **Append-only** | Immutable accept/decline decision trail |
| `outreach_batch` | Retained | Bulk outreach campaigns linked to `organisation`, `job_requirement`, `lookup_contact_channel` |
| `outreach_recipient` | Retained | DB trigger enforces `fn_is_candidate_blocked()` so blocked parties cannot outreach candidates |
| `sourcing_shortlist_entry` | Retained | Connects consultant sourcing directly to `job_shortlist` (Module 2) |

## Subscriptions, Wallet, Payments and Download History Module (16 additional logical tables — Rule Group 10 Complete)
### Lookups (6 tables)
| Table | Purpose |
|---|---|
| `lookup_subscription_status` | `trial`, `active`, `past_due`, `cancelled`, `expired` |
| `lookup_billing_cycle` | `monthly`, `quarterly`, `annual`, `custom` |
| `lookup_payment_status` | `pending`, `authorized`, `captured`, `failed`, `refunded`, `partially_refunded` |
| `lookup_invoice_status` | `draft`, `issued`, `paid`, `void`, `overdue` |
| `lookup_wallet_entry_type` | `recharge`, `credit_consume_posting`, `credit_consume_download`, `credit_consume_outreach`, `refund_credit`, `adjustment`, `reversal` |
| `lookup_refund_status` | `requested`, `approved`, `processed`, `failed`, `rejected` |

### Core, Ledger & Partitioned Tables (10 tables)
| Table | Lifecycle | Partitioned | Key Notes |
|---|---|---|---|
| `subscription_plan` | Active flag | No | Price + currency, included users/devices/credits |
| `plan_entitlement` | Hard-delete | No | JSONB entitlements per plan |
| `subscription` | Retained | No | **`EXCLUDE USING gist` non-overlapping periods per licence (B47 / Rule Group 10)** |
| `payment_order` | Retained | No | `[Sensitive]` Section 6 gateway boundary (no card/bank data) |
| `invoice` | Retained | No | Subtotal + tax = total CHECK, unique invoice number |
| `payment_refund` | Retained | No | External refund ref + idempotency key |
| `wallet_account` | Retained | No | 1:1 per `account`; reconciled via `vw_wallet_balance_reconciliation` |
| `wallet_ledger_entry` | **Append-only** | No | Corrections reference `reversal_of_entry_id` |
| `payment_ledger_entry` | **Append-only** | No | Debit/credit entries; corrections reference `reversal_of_entry_id` |
| `profile_download_history` | **Append-only** | **Yes (`RANGE` monthly on `downloaded_at`)** | Actor, subject, resume version, wallet entry, credits deducted |

## Notifications, Preferences and Community Module (18 additional logical tables — Phase 4 Complete)
### Lookups (6 tables)
`lookup_notification_channel`, `lookup_delivery_status`, `lookup_alert_frequency`, `lookup_reaction_type`, `lookup_ticket_status`, `lookup_ticket_priority`

### Core, Audit & Partitioned Tables (12 tables)
| Table | Lifecycle | Partitioned | Key Notes |
|---|---|---|---|
| `user_notification_preference` | Active flag | No | Per user + channel + event code |
| `user_job_alert_preference` | Active flag | No | Frequency lookup + JSONB filter criteria |
| `user_language_preference` | Retained | No | 1:1 per `app_user` → `language` |
| `user_privacy_setting` | Retained | No | Email/phone visibility, outreach, public indexing |
| `notification` | Retained | No | Concise summary only (Section 6 messaging boundary) |
| `community_post` | Soft-delete | No | Self-FK `parent_post_id` for threaded replies |
| `community_post_reaction` | Hard-delete | No | Unique reaction per user/post/type |
| `support_ticket` | Retained | No | Helpdesk tickets with status & priority lookups |
| `faq_entry` | Published flag | No | Multilingual FAQs keyed by `(faq_code, content_language_id)` |
| `referral_event` | **Append-only** | No | Linked to Module 1 `candidate_referral` |
| `notification_delivery` | **Append-only** | **Yes (`RANGE` monthly on `queued_at`)** | High-volume delivery log (B57 / B73) |
| `social_share_event` | **Append-only** | **Yes (`RANGE` monthly on `shared_at`)** | Section 6 outbound share events only |

## Analytics Layer and Reporting Marts (12 additional logical tables — ALL 11 Docket Modules Complete)
### Dimensions (6 tables — prefixed `anl_dim_`, SCD Type 2 where mutable)
- `anl_dim_date` (seeded 2026-01-01 to 2027-12-31)
- `anl_dim_geography` (conformed `city`/`state`/`country`)
- `anl_dim_organisation` (SCD Type 2 → `organisation`)
- `anl_dim_job_requirement` (SCD Type 2 → `job_requirement`)
- `anl_dim_candidate` (SCD Type 2 → `candidate_profile`)
- `anl_dim_gig_worker` (SCD Type 2 → `gig_worker_profile`)

### Facts & Daily Aggregates (6 tables — prefixed `anl_fact_` / `anl_agg_`)
- `anl_fact_application` (grain: 1 row per `job_application`)
- `anl_fact_gig_assignment` (grain: 1 row per `gig_assignment`)
- `anl_fact_revenue_transaction` (grain: 1 row per `payment_order`)
- `anl_fact_profile_engagement` (grain: daily per candidate + organisation)
- `anl_agg_daily_hiring_pipeline` (pre-aggregated daily hiring funnel)
- `anl_agg_daily_gig_marketplace` (pre-aggregated daily gig KPIs)
- Materialized view: `anl_mv_platform_kpi_snapshot` + refresh function `anl_fn_refresh_kpi_marts()`
