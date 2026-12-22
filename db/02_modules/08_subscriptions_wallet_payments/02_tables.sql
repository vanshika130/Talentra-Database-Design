-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/02_modules/08_subscriptions_wallet_payments/02_tables.sql
-- Module: Subscriptions, Wallet, Payments and Download History (Phase 3)
-- Scope: Plans, entitlements, non-overlapping subscriptions per licence (B47),
--        payment orders (Section 6 gateway boundary), invoices, refunds,
--        wallets, append-only wallet & payment ledgers (Rule Group 10).
-- Standards: Section 5 (Rule Groups 1, 2, 3, 4, 6, 10)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- ----------------------------------------------------------------------------
-- 1. subscription_plan & plan_entitlement
-- ----------------------------------------------------------------------------
CREATE TABLE subscription_plan (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code                    VARCHAR(50)   NOT NULL,
    plan_name               VARCHAR(150)  NOT NULL,
    billing_cycle_id        BIGINT        NOT NULL REFERENCES lookup_billing_cycle(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    price_amount            NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    included_users          INTEGER       NOT NULL,
    included_devices_per_user INTEGER     NOT NULL,
    included_credits        NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    is_active               BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_subscription_plan_code UNIQUE (code),
    CONSTRAINT chk_plan_price CHECK (price_amount >= 0 AND currency_code = UPPER(currency_code)),
    CONSTRAINT chk_plan_users_devices CHECK (included_users > 0 AND included_devices_per_user > 0),
    CONSTRAINT chk_plan_credits CHECK (included_credits >= 0)
);

CREATE TRIGGER trg_subscription_plan_updated_at
    BEFORE UPDATE ON subscription_plan
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE plan_entitlement (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    subscription_plan_id    BIGINT       NOT NULL REFERENCES subscription_plan(id) ON UPDATE CASCADE ON DELETE CASCADE,
    entitlement_code        VARCHAR(80)  NOT NULL,
    entitlement_value_json  JSONB        NOT NULL,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_plan_entitlement UNIQUE (subscription_plan_id, entitlement_code)
);

-- ----------------------------------------------------------------------------
-- 2. subscription (Rule Group 10 / B47: non-overlapping periods per licence!)
-- ----------------------------------------------------------------------------
CREATE TABLE subscription (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id              BIGINT       NOT NULL REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    licence_id              BIGINT       NOT NULL REFERENCES licence(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    subscription_plan_id    BIGINT       NOT NULL REFERENCES subscription_plan(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    subscription_status_id  BIGINT       NOT NULL REFERENCES lookup_subscription_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    period_start_at         TIMESTAMPTZ  NOT NULL,
    period_end_at           TIMESTAMPTZ  NOT NULL,
    auto_renew              BOOLEAN      NOT NULL DEFAULT TRUE,
    cancelled_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    created_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_by              BIGINT       NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_subscription_period CHECK (period_end_at > period_start_at),
    CONSTRAINT excl_subscription_no_overlap_per_licence EXCLUDE USING gist (
        licence_id WITH =,
        tstzrange(period_start_at, period_end_at, '[)') WITH &&
    )
);
CREATE INDEX idx_subscription_account_id ON subscription (account_id, subscription_status_id);

CREATE TRIGGER trg_subscription_updated_at
    BEFORE UPDATE ON subscription
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON TABLE subscription IS 'Subscription periods per licence; enforces non-overlapping periods via EXCLUDE USING gist (Rule Group 10 / B47).';

-- ----------------------------------------------------------------------------
-- 3. payment_order (Section 6 Payment Gateway boundary - NO card/bank data)
-- ----------------------------------------------------------------------------
CREATE TABLE payment_order (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id              BIGINT        NOT NULL REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    subscription_id         BIGINT        REFERENCES subscription(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    payment_status_id       BIGINT        NOT NULL REFERENCES lookup_payment_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    provider_code           VARCHAR(60)   NOT NULL,
    external_payment_ref    VARCHAR(150),
    idempotency_key         VARCHAR(100)  NOT NULL,
    amount                  NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_payment_order_external_ref UNIQUE (provider_code, external_payment_ref),
    CONSTRAINT uq_payment_order_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_payment_order_amount CHECK (amount >= 0 AND currency_code = UPPER(currency_code))
);
CREATE INDEX idx_payment_order_account_status ON payment_order (account_id, payment_status_id);

CREATE TRIGGER trg_payment_order_updated_at
    BEFORE UPDATE ON payment_order
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

COMMENT ON COLUMN payment_order.external_payment_ref IS '[Sensitive] External gateway transaction reference only; never store card or bank details.';

-- ----------------------------------------------------------------------------
-- 4. invoice & payment_refund
-- ----------------------------------------------------------------------------
CREATE TABLE invoice (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id              BIGINT        NOT NULL REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    subscription_id         BIGINT        REFERENCES subscription(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    payment_order_id        BIGINT        REFERENCES payment_order(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    invoice_number          VARCHAR(60)   NOT NULL,
    invoice_status_id       BIGINT        NOT NULL REFERENCES lookup_invoice_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    subtotal_amount         NUMERIC(14,2) NOT NULL,
    tax_amount              NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    total_amount            NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    issued_at               TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    due_at                  TIMESTAMPTZ,
    paid_at                 TIMESTAMPTZ,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_invoice_number UNIQUE (invoice_number),
    CONSTRAINT chk_invoice_amounts CHECK (
        currency_code = UPPER(currency_code) AND
        subtotal_amount >= 0 AND tax_amount >= 0 AND
        total_amount = subtotal_amount + tax_amount
    )
);
CREATE INDEX idx_invoice_account_status ON invoice (account_id, invoice_status_id);

CREATE TRIGGER trg_invoice_updated_at
    BEFORE UPDATE ON invoice
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE payment_refund (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_order_id        BIGINT        NOT NULL REFERENCES payment_order(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    refund_status_id        BIGINT        NOT NULL REFERENCES lookup_refund_status(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    external_refund_ref     VARCHAR(150),
    idempotency_key         VARCHAR(100)  NOT NULL,
    refund_amount           NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    reason_text             VARCHAR(500),
    processed_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_payment_refund_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_payment_refund_amount CHECK (refund_amount > 0 AND currency_code = UPPER(currency_code))
);
CREATE INDEX idx_payment_refund_order_id ON payment_refund (payment_order_id);

CREATE TRIGGER trg_payment_refund_updated_at
    BEFORE UPDATE ON payment_refund
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- ----------------------------------------------------------------------------
-- 5. wallet_account & append-only wallet_ledger_entry (Rule Group 10)
-- ----------------------------------------------------------------------------
CREATE TABLE wallet_account (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id              BIGINT        NOT NULL REFERENCES account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    cached_balance_credits  NUMERIC(14,2) NOT NULL DEFAULT 0.00,
    currency_code           CHAR(3)       NOT NULL,
    is_active               BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_wallet_account_account_id UNIQUE (account_id),
    CONSTRAINT chk_wallet_balance_non_neg CHECK (cached_balance_credits >= 0),
    CONSTRAINT chk_wallet_ccy_upper CHECK (currency_code = UPPER(currency_code))
);

CREATE TRIGGER trg_wallet_account_updated_at
    BEFORE UPDATE ON wallet_account
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE wallet_ledger_entry (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    wallet_account_id       BIGINT        NOT NULL REFERENCES wallet_account(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    wallet_entry_type_id    BIGINT        NOT NULL REFERENCES lookup_wallet_entry_type(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    credit_delta            NUMERIC(14,2) NOT NULL,
    monetary_amount         NUMERIC(14,2),
    currency_code           CHAR(3)       NOT NULL,
    payment_order_id        BIGINT        REFERENCES payment_order(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    payment_refund_id       BIGINT        REFERENCES payment_refund(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    reversal_of_entry_id    BIGINT        REFERENCES wallet_ledger_entry(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    reference_entity_name   VARCHAR(80),
    reference_entity_id     BIGINT,
    idempotency_key         VARCHAR(100)  NOT NULL,
    occurred_at             TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_wallet_ledger_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_wallet_ledger_ccy_upper CHECK (currency_code = UPPER(currency_code))
);
CREATE INDEX idx_wallet_ledger_account_time ON wallet_ledger_entry (wallet_account_id, occurred_at DESC);

CREATE TRIGGER trg_wallet_ledger_append_only
    BEFORE UPDATE OR DELETE ON wallet_ledger_entry
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE wallet_ledger_entry IS 'Append-only wallet credit ledger (Rule Group 10). Corrections must insert a new row referencing reversal_of_entry_id.';

-- ----------------------------------------------------------------------------
-- 6. payment_ledger_entry (Append-only payment ledger per Rule Group 10)
-- ----------------------------------------------------------------------------
CREATE TABLE payment_ledger_entry (
    id                      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    payment_order_id        BIGINT        NOT NULL REFERENCES payment_order(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    entry_direction         CHAR(6)       NOT NULL,
    amount                  NUMERIC(14,2) NOT NULL,
    currency_code           CHAR(3)       NOT NULL,
    reversal_of_entry_id    BIGINT        REFERENCES payment_ledger_entry(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    external_txn_ref        VARCHAR(150),
    idempotency_key         VARCHAR(100)  NOT NULL,
    occurred_at             TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    created_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    updated_at              TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_by              BIGINT        NOT NULL REFERENCES app_user(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_payment_ledger_idempotency UNIQUE (idempotency_key),
    CONSTRAINT chk_payment_ledger_direction CHECK (entry_direction IN ('debit', 'credit')),
    CONSTRAINT chk_payment_ledger_amount CHECK (amount > 0 AND currency_code = UPPER(currency_code))
);
CREATE INDEX idx_payment_ledger_order_time ON payment_ledger_entry (payment_order_id, occurred_at DESC);

CREATE TRIGGER trg_payment_ledger_append_only
    BEFORE UPDATE OR DELETE ON payment_ledger_entry
    FOR EACH ROW EXECUTE FUNCTION fn_enforce_append_only();

COMMENT ON TABLE payment_ledger_entry IS 'Append-only financial payment ledger (Rule Group 10). Corrections reference reversal_of_entry_id.';
