-- HF-46: Database installation validation

DO $$
DECLARE
    v_check RECORD;
    v_table TEXT;
    v_has_rows BOOLEAN;
    v_passed INTEGER := 0;

    v_expected_tables TEXT[] := ARRAY[
        'countries',
        'categories',
        'customers',
        'employees',
        'shippers',
        'suppliers',
        'products',
        'orders',
        'order_details',
        'employee_supervisors',
        'product_suppliers',
        'order_shippers'
    ];

BEGIN

    -- 1. Validate deployment environment

    IF current_database() <> 'hungry_foods_hf46_test' THEN
        RAISE EXCEPTION
            'Use the disposable database hungry_foods_hf46_test.';
    END IF;

    IF to_regnamespace('erp') IS NULL THEN
        RAISE EXCEPTION 'Schema erp does not exist.';
    END IF;

    RAISE NOTICE 'PASS: deployment environment';


    -- 2. Validate database structure

    FOR v_check IN

        WITH erp_tables AS (
            SELECT oid, relname
            FROM pg_class
            WHERE relnamespace = 'erp'::regnamespace
              AND relkind = 'r'
        ),

        erp_columns AS (
            SELECT a.*
            FROM pg_attribute a
            JOIN erp_tables t ON t.oid = a.attrelid
            WHERE a.attnum > 0
              AND NOT a.attisdropped
        ),

        erp_constraints AS (
            SELECT c.*
            FROM pg_constraint c
            JOIN erp_tables t ON t.oid = c.conrelid
        ),

        erp_indexes AS (
            SELECT i.*
            FROM pg_index i
            JOIN erp_tables t ON t.oid = i.indrelid
        ),

        erp_triggers AS (
            SELECT g.*
            FROM pg_trigger g
            JOIN erp_tables t ON t.oid = g.tgrelid
            WHERE NOT g.tgisinternal
        )

        SELECT
            'Tables' AS object_name,
            COUNT(*) AS actual,
            12 AS expected
        FROM erp_tables

        UNION ALL

        SELECT 'Columns', COUNT(*), 70
        FROM erp_columns

        UNION ALL

        SELECT 'Mandatory columns', COUNT(*), 49
        FROM erp_columns
        WHERE attnotnull

        UNION ALL

        SELECT 'Nullable columns', COUNT(*), 21
        FROM erp_columns
        WHERE NOT attnotnull

        UNION ALL

        SELECT 'Identity columns', COUNT(*), 8
        FROM erp_columns
        WHERE attidentity = 'a'

        UNION ALL

        SELECT 'Explicit defaults', COUNT(*), 4
        FROM erp_columns
        WHERE atthasdef
          AND attidentity = ''

        UNION ALL

        SELECT 'Primary keys', COUNT(*), 12
        FROM erp_constraints
        WHERE contype = 'p'

        UNION ALL

        SELECT 'Foreign keys', COUNT(*), 16
        FROM erp_constraints
        WHERE contype = 'f'

        UNION ALL

        SELECT 'Check constraints', COUNT(*), 14
        FROM erp_constraints
        WHERE contype = 'c'

        UNION ALL

        SELECT 'ON UPDATE RESTRICT', COUNT(*), 16
        FROM erp_constraints
        WHERE contype = 'f'
          AND confupdtype = 'r'

        UNION ALL

        SELECT 'ON DELETE RESTRICT', COUNT(*), 14
        FROM erp_constraints
        WHERE contype = 'f'
          AND confdeltype = 'r'

        UNION ALL

        SELECT 'ON DELETE CASCADE', COUNT(*), 2
        FROM erp_constraints
        WHERE contype = 'f'
          AND confdeltype = 'c'

        UNION ALL

        SELECT 'Indexes', COUNT(*), 23
        FROM erp_indexes

        UNION ALL

        SELECT 'Valid and ready indexes', COUNT(*), 23
        FROM erp_indexes
        WHERE indisvalid
          AND indisready

        UNION ALL

        SELECT 'Unique indexes', COUNT(*), 15
        FROM erp_indexes
        WHERE indisunique

        UNION ALL

        SELECT 'ICU unique expression indexes', COUNT(*), 2
        FROM erp_indexes i
        JOIN pg_class ix
            ON ix.oid = i.indexrelid
        JOIN pg_collation c
            ON c.oid = i.indcollation[0]
        WHERE ix.relname IN (
            'uq_countries_name',
            'uq_categories_name'
        )
          AND i.indisunique
          AND i.indexprs IS NOT NULL
          AND c.collname = 'und-x-icu'
          AND c.collnamespace = 'pg_catalog'::regnamespace
          AND c.collisdeterministic

        UNION ALL

        SELECT 'Partial unique CEO index', COUNT(*), 1
        FROM erp_indexes i
        JOIN pg_class ix
            ON ix.oid = i.indexrelid
        WHERE ix.relname = 'uq_employees_single_ceo'
          AND i.indisunique
          AND i.indpred IS NOT NULL

        UNION ALL

        SELECT 'Functions', COUNT(*), 26
        FROM pg_proc
        WHERE pronamespace = 'erp'::regnamespace
          AND prokind = 'f'

        UNION ALL

        SELECT 'Application triggers', COUNT(*), 32
        FROM erp_triggers

        UNION ALL

        SELECT 'Enabled application triggers', COUNT(*), 32
        FROM erp_triggers
        WHERE tgenabled IN ('O', 'A')

        UNION ALL

        SELECT 'Deferred constraint triggers', COUNT(*), 13
        FROM erp_triggers
        WHERE tgdeferrable
          AND tginitdeferred

    LOOP

        IF v_check.actual <> v_check.expected THEN
            RAISE EXCEPTION
                'FAIL: % | expected %, found %',
                v_check.object_name,
                v_check.expected,
                v_check.actual;
        END IF;

        RAISE NOTICE
            'PASS: % | %/%',
            v_check.object_name,
            v_check.actual,
            v_check.expected;

        v_passed := v_passed + 1;

    END LOOP;


    -- 3. Validate expected tables and clean installation

    FOREACH v_table IN ARRAY v_expected_tables
    LOOP

        IF NOT EXISTS (
            SELECT 1
            FROM pg_class
            WHERE relnamespace = 'erp'::regnamespace
              AND relname = v_table
              AND relkind = 'r'
        ) THEN
            RAISE EXCEPTION
                'FAIL: missing expected table erp.%', v_table;
        END IF;

        EXECUTE format(
            'SELECT EXISTS (SELECT 1 FROM erp.%I)',
            v_table
        )
        INTO v_has_rows;

        IF v_has_rows THEN
            RAISE EXCEPTION
                'FAIL: unexpected data in erp.%', v_table;
        END IF;

    END LOOP;

    RAISE NOTICE 'PASS: all 12 expected tables exist and are empty';

    RAISE NOTICE
        'HF46 structural validation: %/21 passed.',
        v_passed;

    RAISE NOTICE
        'HF46 installation validation completed successfully.';

END;
$$;