-- HF-46: Hungry Foods database deployment
-- Execute using psql against a fresh database.

\set ON_ERROR_STOP on

\echo 'Starting Hungry Foods database deployment...'

-- Pre-deployment validation

DO $$
BEGIN
    IF to_regnamespace('erp') IS NOT NULL THEN
        RAISE EXCEPTION
            'Schema erp already exists. A fresh database is required.';
    END IF;

    IF current_setting('server_encoding') <> 'UTF8' THEN
        RAISE EXCEPTION
            'UTF8 database encoding is required.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_collation
        WHERE collname = 'und-x-icu'
          AND collnamespace = 'pg_catalog'::regnamespace
          AND collisdeterministic
    ) THEN
        RAISE EXCEPTION
            'Required deterministic ICU collation is unavailable.';
    END IF;

    RAISE NOTICE 'Pre-deployment validation passed.';
END;
$$;


-- Database installation

\echo 'Step 1: Creating schema'
\ir ddl/01_create_schema.sql

\echo 'Step 2: Creating tables'
\ir ddl/02_create_tables.sql

\echo 'Step 3: Creating foreign keys'
\ir ddl/03_create_constraints.sql

\echo 'Step 4: Creating initial indexes'
\ir ddl/04_create_indexes.sql

\echo 'Step 5: Implementing minimum participation'
\ir ddl/05_create_minimum_participation_constraints.sql

\echo 'Step 6: Implementing employee hierarchy'
\ir ddl/06_create_employee_hierarchy_and_lifecycle_rules.sql

\echo 'Step 7: Implementing order lifecycle and inventory'
\ir ddl/07_create_order_lifecycle_and_inventory_rules.sql

\echo 'Hungry Foods database deployment completed successfully.'