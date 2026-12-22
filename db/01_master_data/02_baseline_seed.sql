-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/01_master_data/02_baseline_seed.sql
-- Purpose: Baseline reference data seed DML (separated from DDL for clean
--          enterprise migrations and environment repeatability).
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';
-- Seed Essential Baseline Reference Rows (idempotent-friendly initial init)
-- ----------------------------------------------------------------------------
INSERT INTO language (code, native_name, is_ui_supported, sort_order) VALUES
    ('en', 'English', TRUE, 1),
    ('hi', 'à¤¹à¤¿à¤¨à¥à¤¦à¥€', TRUE, 2),
    ('es', 'EspaÃ±ol', TRUE, 3);

INSERT INTO country (iso_alpha2, phone_dial_code, currency_code, name_label_key, sort_order) VALUES
    ('IN', '+91', 'INR', 'country.india', 1),
    ('US', '+1',  'USD', 'country.united_states', 2),
    ('GB', '+44', 'GBP', 'country.united_kingdom', 3);

INSERT INTO lookup_gender (code, name_label_key, sort_order) VALUES
    ('female', 'gender.female', 1),
    ('male', 'gender.male', 2),
    ('non_binary', 'gender.non_binary', 3),
    ('prefer_not_to_say', 'gender.prefer_not_to_say', 4);

INSERT INTO lookup_proficiency_level (code, name_label_key, rank_value, sort_order) VALUES
    ('beginner', 'proficiency.beginner', 1, 1),
    ('intermediate', 'proficiency.intermediate', 2, 2),
    ('advanced', 'proficiency.advanced', 3, 3),
    ('expert', 'proficiency.expert', 4, 4);

INSERT INTO lookup_notice_period (code, name_label_key, days_approx, sort_order) VALUES
    ('immediate', 'notice.immediate', 0, 1),
    ('15_days', 'notice.15_days', 15, 2),
    ('30_days', 'notice.30_days', 30, 3),
    ('60_days', 'notice.60_days', 60, 4),
    ('90_days', 'notice.90_days', 90, 5);

INSERT INTO lookup_contact_channel (code, name_label_key, sort_order) VALUES
    ('email', 'contact.email', 1),
    ('mobile', 'contact.mobile', 2),
    ('whatsapp', 'contact.whatsapp', 3);

INSERT INTO lookup_project_type (code, name_label_key, sort_order) VALUES
    ('professional', 'project.professional', 1),
    ('academic', 'project.academic', 2),
    ('gig', 'project.gig', 3),
    ('open_source', 'project.open_source', 4);

INSERT INTO lookup_assessment_status (code, name_label_key, sort_order) VALUES
    ('in_progress', 'assessment.in_progress', 1),
    ('submitted', 'assessment.submitted', 2),
    ('expired', 'assessment.expired', 3),
    ('graded', 'assessment.graded', 4);

INSERT INTO lookup_enrolment_status (code, name_label_key, sort_order) VALUES
    ('enrolled', 'enrolment.enrolled', 1),
    ('in_progress', 'enrolment.in_progress', 2),
    ('completed', 'enrolment.completed', 3),
    ('dropped', 'enrolment.dropped', 4);

INSERT INTO lookup_shortlist_action (code, name_label_key, sort_order) VALUES
    ('shortlisted', 'shortlist.shortlisted', 1),
    ('bookmarked', 'shortlist.bookmarked', 2),
    ('removed', 'shortlist.removed', 3);

INSERT INTO lookup_activity_event_type (code, name_label_key, sort_order) VALUES
    ('login', 'activity.login', 1),
    ('profile_updated', 'activity.profile_updated', 2),
    ('resume_uploaded', 'activity.resume_uploaded', 3),
    ('resume_downloaded', 'activity.resume_downloaded', 4),
    ('assessment_completed', 'activity.assessment_completed', 5),
    ('course_completed', 'activity.course_completed', 6);

INSERT INTO lookup_referral_status (code, name_label_key, sort_order) VALUES
    ('invited', 'referral.invited', 1),
    ('registered', 'referral.registered', 2),
    ('qualified', 'referral.qualified', 3),
    ('expired', 'referral.expired', 4);

INSERT INTO employment_type (code, name_label_key, sort_order) VALUES
    ('full_time', 'employment.full_time', 1),
    ('contract', 'employment.contract', 2),
    ('part_time', 'employment.part_time', 3),
    ('internship', 'employment.internship', 4),
    ('apprenticeship', 'employment.apprenticeship', 5),
    ('gig', 'employment.gig', 6);

INSERT INTO work_type (code, name_label_key, sort_order) VALUES
    ('onsite', 'work_type.onsite', 1),
    ('remote', 'work_type.remote', 2),
    ('hybrid', 'work_type.hybrid', 3);
