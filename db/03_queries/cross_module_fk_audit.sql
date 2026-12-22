-- ============================================================================
-- Talentra Database - PostgreSQL 16
-- File: db/03_queries/cross_module_fk_audit.sql
-- Purpose: Full database foreign key & referential integrity audit.
-- ============================================================================

-- 1. Count all enforced foreign keys across logical base tables
SELECT COUNT(*) AS total_enforced_fks
FROM vw_cross_module_fk_inventory;

-- 2. Full FK connection map
SELECT *
FROM vw_cross_module_fk_inventory
ORDER BY source_table, source_column;

-- 3. Detect any non-PK *_id columns lacking an enforced FK constraint
SELECT
    c.table_name,
    c.column_name,
    c.data_type
FROM information_schema.columns c
JOIN information_schema.tables t
  ON t.table_schema = c.table_schema AND t.table_name = c.table_name
WHERE c.table_schema = 'public'
  AND t.table_type = 'BASE TABLE'
  AND t.table_name NOT LIKE 'part_%'
  AND c.column_name LIKE '%\_id' ESCAPE '\'
  AND c.column_name <> 'id'
  AND NOT EXISTS (
      SELECT 1
      FROM vw_cross_module_fk_inventory fk
      WHERE fk.source_table = c.table_name
        AND fk.source_column = c.column_name
  )
ORDER BY c.table_name, c.column_name;
