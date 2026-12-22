-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/08_subscriptions_wallet_payments/01_lookups_and_seed.sql
-- Module: Subscriptions, Wallet, Payments and Download History (Phase 3)
-- Purpose: Enumeration lookup tables & baseline seed data for subscriptions,
--          billing, payments, invoices, refunds, and wallet ledger entries.
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 7, 10)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

CREATE TABLE lookup_subscription_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_subscription_status_code UNIQUE (code)
);

CREATE TABLE lookup_billing_cycle (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_billing_cycle_code UNIQUE (code)
);

CREATE TABLE lookup_payment_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_payment_status_code UNIQUE (code)
);

CREATE TABLE lookup_invoice_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_invoice_status_code UNIQUE (code)
);

CREATE TABLE lookup_wallet_entry_type (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(50)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_wallet_entry_type_code UNIQUE (code)
);

CREATE TABLE lookup_refund_status (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(40)  NOT NULL,
    name_label_key  VARCHAR(150) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    sort_order      INTEGER      NOT NULL DEFAULT 100,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by      BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lookup_refund_status_code UNIQUE (code)
);

-- ----------------------------------------------------------------------------
-- Baseline Seed Data
-- ----------------------------------------------------------------------------
INSERT INTO lookup_subscription_status (code, name_label_key, sort_order) VALUES
    ('trial', 'sub_status.trial', 1),
    ('active', 'sub_status.active', 2),
    ('past_due', 'sub_status.past_due', 3),
    ('cancelled', 'sub_status.cancelled', 4),
    ('expired', 'sub_status.expired', 5);

INSERT INTO lookup_billing_cycle (code, name_label_key, sort_order) VALUES
    ('monthly', 'billing_cycle.monthly', 1),
    ('quarterly', 'billing_cycle.quarterly', 2),
    ('annual', 'billing_cycle.annual', 3),
    ('custom', 'billing_cycle.custom', 4);

INSERT INTO lookup_payment_status (code, name_label_key, sort_order) VALUES
    ('pending', 'payment_status.pending', 1),
    ('authorized', 'payment_status.authorized', 2),
    ('captured', 'payment_status.captured', 3),
    ('failed', 'payment_status.failed', 4),
    ('refunded', 'payment_status.refunded', 5),
    ('partially_refunded', 'payment_status.partially_refunded', 6);

INSERT INTO lookup_invoice_status (code, name_label_key, sort_order) VALUES
    ('draft', 'invoice_status.draft', 1),
    ('issued', 'invoice_status.issued', 2),
    ('paid', 'invoice_status.paid', 3),
    ('void', 'invoice_status.void', 4),
    ('overdue', 'invoice_status.overdue', 5);

INSERT INTO lookup_wallet_entry_type (code, name_label_key, sort_order) VALUES
    ('recharge', 'wallet_entry.recharge', 1),
    ('credit_consume_posting', 'wallet_entry.consume_posting', 2),
    ('credit_consume_download', 'wallet_entry.consume_download', 3),
    ('credit_consume_outreach', 'wallet_entry.consume_outreach', 4),
    ('refund_credit', 'wallet_entry.refund_credit', 5),
    ('adjustment', 'wallet_entry.adjustment', 6),
    ('reversal', 'wallet_entry.reversal', 7);

INSERT INTO lookup_refund_status (code, name_label_key, sort_order) VALUES
    ('requested', 'refund_status.requested', 1),
    ('approved', 'refund_status.approved', 2),
    ('processed', 'refund_status.processed', 3),
    ('failed', 'refund_status.failed', 4),
    ('rejected', 'refund_status.rejected', 5);
