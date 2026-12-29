-- HF-45: Initial indexes functional tests

BEGIN ISOLATION LEVEL SERIALIZABLE;

SET CONSTRAINTS ALL DEFERRED;

DO $$
DECLARE
    v_prefix TEXT := 'HF45 ' || txid_current()::TEXT;
    v_name TEXT := v_prefix || ' Cafe';
    v_accented_name TEXT := '  ' || v_prefix || ' Café  ';

    v_codes TEXT[];
    v_category_a INTEGER;
    v_category_b INTEGER;
    v_supplier_id INTEGER;

    v_variants TEXT[];
    v_variant TEXT;
    v_index TEXT;
    v_passed INTEGER := 0;

BEGIN

    -- 1. Select unused country codes for test fixtures

    SELECT ARRAY_AGG(code ORDER BY code)
    INTO v_codes
    FROM (
        SELECT 'X' || CHR(a.n) || CHR(b.n) AS code
        FROM generate_series(65, 90) AS a(n)
        CROSS JOIN generate_series(65, 90) AS b(n)
        WHERE NOT EXISTS (
            SELECT 1
            FROM erp.countries c
            WHERE c.country_code =
                'X' || CHR(a.n) || CHR(b.n)
        )
        ORDER BY 1
        LIMIT 3
    ) AS available;

    IF COALESCE(CARDINALITY(v_codes), 0) < 3 THEN
        RAISE EXCEPTION 'Not enough unused country codes.';
    END IF;


    -- 2. Create valid country fixtures

    INSERT INTO erp.countries (
        country_code,
        country_name
    )
    VALUES
        (v_codes[1], v_name),
        (v_codes[2], v_accented_name);

    v_passed := v_passed + 1;

    RAISE NOTICE
        'PASS P01: distinct country names and accents accepted';


    -- 3. Create valid category fixtures

    INSERT INTO erp.categories (category_name)
    VALUES (v_name)
    RETURNING category_id INTO v_category_a;

    INSERT INTO erp.categories (category_name)
    VALUES (v_accented_name)
    RETURNING category_id INTO v_category_b;


    -- 4. Satisfy minimum participation constraints

    INSERT INTO erp.suppliers (
        supplier_name,
        country_code
    )
    VALUES (v_prefix || ' Supplier', v_codes[1])
    RETURNING supplier_id INTO v_supplier_id;

    INSERT INTO erp.products (
        product_name,
        category_id,
        unit_price
    )
    VALUES
        (v_prefix || ' Product A', v_category_a, 10),
        (v_prefix || ' Product B', v_category_b, 20);

    INSERT INTO erp.product_suppliers (
        product_id,
        supplier_id
    )
    SELECT product_id, v_supplier_id
    FROM erp.products
    WHERE category_id IN (
        v_category_a,
        v_category_b
    );

    SET CONSTRAINTS ALL IMMEDIATE;

    v_passed := v_passed + 1;

    RAISE NOTICE
        'PASS P02: distinct category names and accents accepted';

    SET CONSTRAINTS ALL DEFERRED;


    -- 5. Duplicate name variations

    v_variants := ARRAY[
        v_name,
        UPPER(v_name),
        '  ' || v_name || '  ',
        '  ' || UPPER(v_name) || '  ',
        v_prefix || ' CAFÉ'
    ];


    -- 6. Country uniqueness tests

    FOREACH v_variant IN ARRAY v_variants
    LOOP
        BEGIN
            INSERT INTO erp.countries (
                country_code,
                country_name
            )
            VALUES (v_codes[3], v_variant);

            RAISE EXCEPTION
                'FAIL: duplicate country name accepted: %',
                v_variant;

        EXCEPTION
            WHEN unique_violation THEN

                GET STACKED DIAGNOSTICS
                    v_index = CONSTRAINT_NAME;

                IF v_index IS DISTINCT FROM
                    'uq_countries_name' THEN
                    RAISE;
                END IF;

                v_passed := v_passed + 1;

                RAISE NOTICE
                    'PASS: duplicate country rejected | 23505 | %',
                    v_variant;
        END;
    END LOOP;


    -- 7. Category uniqueness tests

    FOREACH v_variant IN ARRAY v_variants
    LOOP
        BEGIN
            INSERT INTO erp.categories (category_name)
            VALUES (v_variant);

            RAISE EXCEPTION
                'FAIL: duplicate category name accepted: %',
                v_variant;

        EXCEPTION
            WHEN unique_violation THEN

                GET STACKED DIAGNOSTICS
                    v_index = CONSTRAINT_NAME;

                IF v_index IS DISTINCT FROM
                    'uq_categories_name' THEN
                    RAISE;
                END IF;

                v_passed := v_passed + 1;

                RAISE NOTICE
                    'PASS: duplicate category rejected | 23505 | %',
                    v_variant;
        END;
    END LOOP;


    -- 8. Country update test

    BEGIN
        UPDATE erp.countries
        SET country_name = UPPER(v_name)
        WHERE country_code = v_codes[2];

        RAISE EXCEPTION
            'FAIL: duplicate country name accepted on update';

    EXCEPTION
        WHEN unique_violation THEN

            GET STACKED DIAGNOSTICS
                v_index = CONSTRAINT_NAME;

            IF v_index IS DISTINCT FROM
                'uq_countries_name' THEN
                RAISE;
            END IF;

            v_passed := v_passed + 1;

            RAISE NOTICE
                'PASS: duplicate country name rejected on update';
    END;


    -- 9. Category update test

    BEGIN
        UPDATE erp.categories
        SET category_name = UPPER(v_name)
        WHERE category_id = v_category_b;

        RAISE EXCEPTION
            'FAIL: duplicate category name accepted on update';

    EXCEPTION
        WHEN unique_violation THEN

            GET STACKED DIAGNOSTICS
                v_index = CONSTRAINT_NAME;

            IF v_index IS DISTINCT FROM
                'uq_categories_name' THEN
                RAISE;
            END IF;

            v_passed := v_passed + 1;

            RAISE NOTICE
                'PASS: duplicate category name rejected on update';
    END;


    -- 10. Final validation

    SET CONSTRAINTS ALL IMMEDIATE;

    IF v_passed <> 14 THEN
        RAISE EXCEPTION
            'HF45 functional suite failed: %/14 passed.',
            v_passed;
    END IF;

    RAISE NOTICE
        'HF45 functional suite: %/14 passed.',
        v_passed;

    RAISE NOTICE
        'All test fixtures will be rolled back.';

END;
$$;

ROLLBACK;