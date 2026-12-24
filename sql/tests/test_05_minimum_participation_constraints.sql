-- HF-42: Integration tests for minimum participation constraints
-- Prerequisite: apply 05_create_minimum_participation_constraints.sql.
-- Run the entire script in a development/test database with no open transaction.
-- All test data is rolled back. Identity sequences may still advance.
-- Expected constraint violations are caught and reported as PASS notices.
-- An unexpected error aborts the test. Run ROLLBACK if the session remains aborted.

-- Test the isolation guard separately at READ COMMITTED.
BEGIN ISOLATION LEVEL READ COMMITTED;

DO $$
DECLARE
    v_message TEXT;
BEGIN
    BEGIN
        INSERT INTO erp.categories (category_name)
        VALUES ('HF42 isolation test ' || txid_current()::TEXT);

        RAISE EXCEPTION 'Expected the transaction isolation guard to reject the write.';
    EXCEPTION
        WHEN SQLSTATE '25000' THEN
            GET STACKED DIAGNOSTICS v_message = MESSAGE_TEXT;

            IF v_message <> 'Writes to erp.categories require SERIALIZABLE transaction isolation.' THEN
                RAISE EXCEPTION 'Unexpected isolation error: %', v_message;
            END IF;

            RAISE NOTICE 'PASS G01: READ COMMITTED write rejected (25000)';
    END;
END;
$$;

ROLLBACK;

-- Functional tests. Each scenario runs in its own exception subtransaction.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET CONSTRAINTS ALL DEFERRED;

DO $$
DECLARE
    v_tag TEXT := 'HF42 fixture ' || txid_current()::TEXT;
    v_country VARCHAR(3);
    v_cat_a INTEGER;
    v_cat_b INTEGER;
    v_prod_a INTEGER;
    v_prod_b INTEGER;
    v_prod_c INTEGER;
    v_sup_a INTEGER;
    v_sup_b INTEGER;
    v_sup_c INTEGER;
    v_ceo INTEGER;
    v_manager_a INTEGER;
    v_manager_b INTEGER;
    v_employee_a INTEGER;
    v_employee_b INTEGER;
    v_inactive INTEGER;
    v_customer INTEGER;
    v_shipper_a INTEGER;
    v_shipper_b INTEGER;
    v_order_a INTEGER;
    v_order_b INTEGER;
    v_line_a INTEGER;
    v_case RECORD;
    v_statement TEXT;
    v_message TEXT;
    v_state TEXT;
    v_phase TEXT;
    v_passed INTEGER := 0;
BEGIN
    -- Fixtures: always use generated IDs, never assume IDs start at 1.
    -- Reuse an existing country or CEO when present, without modifying them.
    SELECT country_code INTO v_country
    FROM erp.countries
    ORDER BY country_code
    LIMIT 1;

    IF NOT FOUND THEN
        INSERT INTO erp.countries (country_code, country_name)
        VALUES ('BRA', 'Brazil')
        RETURNING country_code INTO v_country;
    END IF;

    SELECT employee_id INTO v_ceo
    FROM erp.employees
    WHERE is_ceo AND termination_date IS NULL
    ORDER BY employee_id
    LIMIT 1;

    IF NOT FOUND THEN
        INSERT INTO erp.employees (
            first_name, last_name, job_title, is_ceo, birth_date, hire_date, country_code
        )
        VALUES (v_tag, 'CEO', 'CEO', TRUE, DATE '1970-01-01', DATE '2000-01-01', v_country)
        RETURNING employee_id INTO v_ceo;

        RAISE NOTICE 'CEO fixture created without a supervisor.';
    ELSE
        RAISE NOTICE 'Reusing existing active CEO % without changing their data.', v_ceo;
    END IF;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, country_code
    )
    VALUES (v_tag, 'Manager A', 'Manager', DATE '1980-01-01', DATE '2010-01-01', v_country)
    RETURNING employee_id INTO v_manager_a;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, country_code
    )
    VALUES (v_tag, 'Manager B', 'Manager', DATE '1980-01-01', DATE '2010-01-01', v_country)
    RETURNING employee_id INTO v_manager_b;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, country_code
    )
    VALUES (v_tag, 'Employee A', 'Analyst', DATE '1990-01-01', DATE '2020-01-01', v_country)
    RETURNING employee_id INTO v_employee_a;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, country_code
    )
    VALUES (v_tag, 'Employee B', 'Analyst', DATE '1990-01-01', DATE '2020-01-01', v_country)
    RETURNING employee_id INTO v_employee_b;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, termination_date, country_code
    )
    VALUES (v_tag, 'Former Employee', 'Analyst', DATE '1990-01-01',
            DATE '2020-01-01', DATE '2024-01-01', v_country)
    RETURNING employee_id INTO v_inactive;

    INSERT INTO erp.employee_supervisors (employee_id, supervisor_id)
    VALUES (v_manager_a, v_ceo), (v_manager_b, v_ceo),
           (v_employee_a, v_manager_a), (v_employee_b, v_manager_b);

    INSERT INTO erp.categories (category_name)
    VALUES (v_tag || ' Category A') RETURNING category_id INTO v_cat_a;

    INSERT INTO erp.categories (category_name)
    VALUES (v_tag || ' Category B') RETURNING category_id INTO v_cat_b;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' Product A', v_cat_a, 10.00, 100) RETURNING product_id INTO v_prod_a;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' Product B', v_cat_b, 20.00, 100) RETURNING product_id INTO v_prod_b;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' Product C', v_cat_b, 30.00, 100) RETURNING product_id INTO v_prod_c;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag || ' Supplier A', v_country) RETURNING supplier_id INTO v_sup_a;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag || ' Supplier B', v_country) RETURNING supplier_id INTO v_sup_b;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag || ' Supplier C', v_country) RETURNING supplier_id INTO v_sup_c;

    INSERT INTO erp.product_suppliers (product_id, supplier_id)
    VALUES (v_prod_a, v_sup_a), (v_prod_b, v_sup_a),
           (v_prod_b, v_sup_b), (v_prod_c, v_sup_c);

    INSERT INTO erp.customers (customer_name, phone, country_code)
    VALUES (v_tag || ' Customer', '00000000000', v_country)
    RETURNING customer_id INTO v_customer;

    INSERT INTO erp.shippers (shipper_name, country_code)
    VALUES (v_tag || ' Shipper A', v_country) RETURNING shipper_id INTO v_shipper_a;

    INSERT INTO erp.shippers (shipper_name, country_code)
    VALUES (v_tag || ' Shipper B', v_country) RETURNING shipper_id INTO v_shipper_b;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (v_customer, v_employee_a, CURRENT_DATE, 5.00,
            v_tag || ' Recipient A', 'Test address', v_country, 'Test city')
    RETURNING order_id INTO v_order_a;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (v_customer, v_employee_b, CURRENT_DATE, 5.00,
            v_tag || ' Recipient B', 'Test address', v_country, 'Test city')
    RETURNING order_id INTO v_order_b;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order_a, v_prod_b, 20.00, 1)
    RETURNING order_detail_id INTO v_line_a;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order_b, v_prod_c, 30.00, 1);

    INSERT INTO erp.order_shippers (order_id, shipper_id)
    VALUES (v_order_a, v_shipper_a), (v_order_b, v_shipper_b);

    -- Force the deferred checks now, without committing the fixtures.
    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;
    RAISE NOTICE 'PASS P01: valid atomic fixture creation; inactive employee needs no supervisor';
    v_passed := v_passed + 1;

    -- Case structure: ID, description, statements, expected SQLSTATE,
    -- expected message pattern, expected phase.
    -- NULL expected SQLSTATE means the case must succeed.
    -- Every case rolls back to the same valid fixture state.
    FOR v_case IN
        SELECT *
        FROM (VALUES
            (
                'N01', 'Category without products',
                ARRAY[
                    format($sql$INSERT INTO erp.categories (category_name) VALUES (%L)$sql$, v_tag || ' Empty category')
                ],
                '23514', '^Category [0-9]+ must have at least one product[.]$', 'VALIDATION'
            ),
            (
                'N02', 'Product without suppliers',
                ARRAY[
                    format($sql$INSERT INTO erp.products (product_name, category_id, unit_price) VALUES (%L, %s, 10.00)$sql$, v_tag || ' Unlinked product', v_cat_b)
                ],
                '23514', '^Product [0-9]+ must have at least one supplier[.]$', 'VALIDATION'
            ),
            (
                'N03', 'Supplier without products',
                ARRAY[
                    format($sql$INSERT INTO erp.suppliers (supplier_name, country_code) VALUES (%L, %L)$sql$, v_tag || ' Unlinked supplier', v_country)
                ],
                '23514', '^Supplier [0-9]+ must have at least one product[.]$', 'VALIDATION'
            ),
            (
                'N04', 'Order without lines (carrier exists)',
                ARRAY[
                    format($sql$WITH new_order AS (INSERT INTO erp.orders (customer_id, employee_id, order_date, freight_cost, delivery_recipient, delivery_address, delivery_country_code, delivery_city) VALUES (%s, %s, CURRENT_DATE, 5.00, %L, 'Test address', %L, 'Test city') RETURNING order_id) INSERT INTO erp.order_shippers (order_id, shipper_id) SELECT order_id, %s FROM new_order$sql$, v_customer, v_employee_a, v_tag || ' No lines', v_country, v_shipper_a)
                ],
                '23514', '^Order [0-9]+ must have at least one order line[.]$', 'VALIDATION'
            ),
            (
                'N05', 'Order without carriers (line exists)',
                ARRAY[
                    format($sql$WITH new_order AS (INSERT INTO erp.orders (customer_id, employee_id, order_date, freight_cost, delivery_recipient, delivery_address, delivery_country_code, delivery_city) VALUES (%s, %s, CURRENT_DATE, 5.00, %L, 'Test address', %L, 'Test city') RETURNING order_id) INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity) SELECT order_id, %s, 20.00, 1 FROM new_order$sql$, v_customer, v_employee_a, v_tag || ' No carrier', v_country, v_prod_b)
                ],
                '23514', '^Order [0-9]+ must have at least one shipper[.]$', 'VALIDATION'
            ),
            (
                'N06', 'Active non-CEO without supervisor',
                ARRAY[
                    format($sql$INSERT INTO erp.employees (first_name, last_name, job_title, birth_date, hire_date, country_code) VALUES (%L, 'Test Employee', 'Analyst', DATE '1990-01-01', DATE '2020-01-01', %L)$sql$, v_tag || ' Unsupervised', v_country)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', 'VALIDATION'
            ),
            (
                'N07', 'Only supervisor is inactive',
                ARRAY[
                    format($sql$WITH new_employee AS (INSERT INTO erp.employees (first_name, last_name, job_title, birth_date, hire_date, country_code) VALUES (%L, 'Test Employee', 'Analyst', DATE '1990-01-01', DATE '2020-01-01', %L) RETURNING employee_id) INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) SELECT employee_id, %s FROM new_employee$sql$, v_tag || ' Inactively supervised', v_country, v_inactive)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', 'VALIDATION'
            ),
            (
                'N08', 'Reassign last product away from category',
                ARRAY[
                    format($sql$UPDATE erp.products SET category_id = %s WHERE product_id = %s$sql$, v_cat_b, v_prod_a)
                ],
                '23514', '^Category [0-9]+ must have at least one product[.]$', 'VALIDATION'
            ),
            (
                'N09', 'Delete last product of a surviving category',
                ARRAY[
                    format($sql$DELETE FROM erp.product_suppliers WHERE product_id = %s$sql$, v_prod_a),
                    format($sql$DELETE FROM erp.products WHERE product_id = %s$sql$, v_prod_a)
                ],
                '23514', '^Category [0-9]+ must have at least one product[.]$', 'VALIDATION'
            ),
            (
                'N10', 'Delete last supplier link of a product',
                ARRAY[
                    format($sql$DELETE FROM erp.product_suppliers WHERE product_id = %s AND supplier_id = %s$sql$, v_prod_a, v_sup_a)
                ],
                '23514', '^Product [0-9]+ must have at least one supplier[.]$', 'VALIDATION'
            ),
            (
                'N11', 'Delete last product link of a supplier',
                ARRAY[
                    format($sql$DELETE FROM erp.product_suppliers WHERE product_id = %s AND supplier_id = %s$sql$, v_prod_b, v_sup_b)
                ],
                '23514', '^Supplier [0-9]+ must have at least one product[.]$', 'VALIDATION'
            ),
            (
                'N12', 'Move last supplier link to another product',
                ARRAY[
                    format($sql$UPDATE erp.product_suppliers SET product_id = %s WHERE product_id = %s AND supplier_id = %s$sql$, v_prod_c, v_prod_a, v_sup_a)
                ],
                '23514', '^Product [0-9]+ must have at least one supplier[.]$', 'VALIDATION'
            ),
            (
                'N13', 'Move last product link to another supplier',
                ARRAY[
                    format($sql$UPDATE erp.product_suppliers SET supplier_id = %s WHERE product_id = %s AND supplier_id = %s$sql$, v_sup_c, v_prod_b, v_sup_b)
                ],
                '23514', '^Supplier [0-9]+ must have at least one product[.]$', 'VALIDATION'
            ),
            (
                'N14', 'Delete last order line',
                ARRAY[
                    format($sql$DELETE FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_a)
                ],
                '23514', '^Order [0-9]+ must have at least one order line[.]$', 'VALIDATION'
            ),
            (
                'N15', 'Delete last carrier assignment',
                ARRAY[
                    format($sql$DELETE FROM erp.order_shippers WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', '^Order [0-9]+ must have at least one shipper[.]$', 'VALIDATION'
            ),
            (
                'N16', 'Move last order line to another order',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET order_id = %s WHERE order_detail_id = %s$sql$, v_order_b, v_line_a)
                ],
                '23514', '^Order [0-9]+ must have at least one order line[.]$', 'VALIDATION'
            ),
            (
                'N17', 'Move last carrier assignment to another order',
                ARRAY[
                    format($sql$UPDATE erp.order_shippers SET order_id = %s WHERE order_id = %s AND shipper_id = %s$sql$, v_order_b, v_order_a, v_shipper_a)
                ],
                '23514', '^Order [0-9]+ must have at least one shipper[.]$', 'VALIDATION'
            ),
            (
                'N18', 'Delete last active supervisor link',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s$sql$, v_employee_a)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', 'VALIDATION'
            ),
            (
                'N19', 'Move last supervisor link to another employee',
                ARRAY[
                    format($sql$UPDATE erp.employee_supervisors SET employee_id = %s WHERE employee_id = %s AND supervisor_id = %s$sql$, v_employee_b, v_employee_a, v_manager_a)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', 'VALIDATION'
            ),
            (
                'N20', 'Replace active supervisor with inactive supervisor',
                ARRAY[
                    format($sql$UPDATE erp.employee_supervisors SET supervisor_id = %s WHERE employee_id = %s AND supervisor_id = %s$sql$, v_inactive, v_employee_a, v_manager_a)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', 'VALIDATION'
            ),
            (
                'N21', 'Terminate sole active supervisor',
                ARRAY[
                    format($sql$UPDATE erp.employees SET termination_date = CURRENT_DATE WHERE employee_id = %s$sql$, v_manager_a)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', 'VALIDATION'
            ),
            (
                'P02', 'Reclassify product and remove empty category atomically',
                ARRAY[
                    format($sql$UPDATE erp.products SET category_id = %s WHERE product_id = %s$sql$, v_cat_b, v_prod_a),
                    format($sql$DELETE FROM erp.categories WHERE category_id = %s$sql$, v_cat_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P03', 'Replace sole supplier link atomically',
                ARRAY[
                    format($sql$DELETE FROM erp.product_suppliers WHERE product_id = %s AND supplier_id = %s$sql$, v_prod_a, v_sup_a),
                    format($sql$INSERT INTO erp.product_suppliers (product_id, supplier_id) VALUES (%s, %s)$sql$, v_prod_a, v_sup_c)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P04', 'Remove supplier and its last association atomically',
                ARRAY[
                    format($sql$DELETE FROM erp.product_suppliers WHERE supplier_id = %s$sql$, v_sup_b),
                    format($sql$DELETE FROM erp.suppliers WHERE supplier_id = %s$sql$, v_sup_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P05', 'Remove product and its links when category and supplier survive',
                ARRAY[
                    format($sql$DELETE FROM erp.product_suppliers WHERE product_id = %s$sql$, v_prod_a),
                    format($sql$DELETE FROM erp.products WHERE product_id = %s$sql$, v_prod_a),
                    format($sql$UPDATE erp.products SET category_id = %s WHERE product_id = %s$sql$, v_cat_a, v_prod_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P06', 'Replace last order line atomically',
                ARRAY[
                    format($sql$DELETE FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_a),
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity) VALUES (%s, %s, 30.00, 2)$sql$, v_order_a, v_prod_c)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P07', 'Replace last carrier atomically',
                ARRAY[
                    format($sql$DELETE FROM erp.order_shippers WHERE order_id = %s$sql$, v_order_a),
                    format($sql$INSERT INTO erp.order_shippers (order_id, shipper_id) VALUES (%s, %s)$sql$, v_order_a, v_shipper_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P08', 'Delete parent order and cascade mandatory children',
                ARRAY[
                    format($sql$DELETE FROM erp.orders WHERE order_id = %s$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P09', 'Replace last supervisor atomically',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s$sql$, v_employee_a),
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P10', 'Keep an alternate active supervisor when one is removed',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_employee_a, v_manager_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P11', 'Terminate supervisor after redirecting reports and removing outdated links',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s OR supervisor_id = %s$sql$, v_manager_a, v_manager_a),
                    format($sql$UPDATE erp.employees SET termination_date = CURRENT_DATE WHERE employee_id = %s$sql$, v_manager_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P12', 'Terminate employee and remove supervision requirement',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s$sql$, v_employee_a),
                    format($sql$UPDATE erp.employees SET termination_date = CURRENT_DATE WHERE employee_id = %s$sql$, v_employee_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'G02', 'TRUNCATE must not bypass row-level constraints',
                ARRAY[
                    'TRUNCATE TABLE erp.order_shippers'
                ],
                '0A000', '^TRUNCATE is not allowed on erp[.]order_shippers because it bypasses minimum participation row triggers[.]$', 'DML'
            )
        ) AS tests (test_id, description, statements, expected_state, expected_message, expected_phase)
    LOOP
        BEGIN
            v_phase := 'DML';

            SET CONSTRAINTS ALL DEFERRED;

            FOREACH v_statement IN ARRAY v_case.statements
            LOOP
                EXECUTE v_statement;
            END LOOP;

            v_phase := 'VALIDATION';

            SET CONSTRAINTS ALL IMMEDIATE;

            IF v_case.expected_state IS NOT NULL THEN
                RAISE EXCEPTION 'Expected rejection, but all statements and deferred checks succeeded.';
            END IF;

            -- Verify the order-deletion case really cascaded to both children.
            IF v_case.test_id = 'P08' AND (
                EXISTS (SELECT 1 FROM erp.orders WHERE order_id = v_order_a)
                OR EXISTS (SELECT 1 FROM erp.order_details WHERE order_id = v_order_a)
                OR EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id = v_order_a)
            ) THEN
                RAISE EXCEPTION 'Expected order and both dependent collections to be deleted.';
            END IF;

            -- Intentional exception restores fixtures after a successful case.
            RAISE EXCEPTION 'HF42 positive test rollback'
                USING ERRCODE = 'P4242';

        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS
                    v_state = RETURNED_SQLSTATE,
                    v_message = MESSAGE_TEXT;

                IF v_case.expected_state IS NULL
                    AND v_state = 'P4242'
                    AND v_message = 'HF42 positive test rollback'
                THEN
                    RAISE NOTICE 'PASS %: %', v_case.test_id, v_case.description;

                ELSIF v_case.expected_state IS NOT NULL
                    AND v_state = v_case.expected_state
                    AND v_message ~ v_case.expected_message
                    AND v_phase = v_case.expected_phase
                THEN
                    RAISE NOTICE 'PASS %: % | % | %',
                        v_case.test_id, v_case.description, v_state, v_message;

                ELSE
                    RAISE EXCEPTION 'FAIL %: % | phase=% | SQLSTATE=% | %',
                        v_case.test_id, v_case.description, v_phase, v_state, v_message;
                END IF;
        END;

        v_passed := v_passed + 1;
        SET CONSTRAINTS ALL DEFERRED;
    END LOOP;

    RAISE NOTICE 'HF42 functional suite: %/% passed.', v_passed, 34;
    RAISE NOTICE 'All test fixtures will be rolled back.';
END;
$$;

ROLLBACK;
