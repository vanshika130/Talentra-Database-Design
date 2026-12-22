-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: 00_extensions_and_helpers.sql
-- Purpose: Extensions and shared trigger functions for audit & append-only logs
-- Standards: Section 5 (Rule Groups 1, 4, 7)
-- ============================================================================

SET client_encoding = 'UTF8';
SET timezone = 'UTC';

-- Useful extensions for production PostgreSQL
CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ----------------------------------------------------------------------------
-- Trigger function: automatically stamp updated_at in UTC on row updates
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

-- ----------------------------------------------------------------------------
-- Trigger function: enforce append-only immutability on audit/history tables
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_enforce_append_only()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Table % is append-only. % operations are prohibited.',
        TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'integrity_constraint_violation';
END;
$$;
