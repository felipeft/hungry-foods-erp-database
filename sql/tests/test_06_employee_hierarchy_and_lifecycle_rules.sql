-- HF-43: Employee hierarchy and lifecycle integration tests
-- Prerequisite: apply 06_create_employee_hierarchy_and_lifecycle_rules.sql.
-- Run in a development/test database with an empty employees table.
-- All fixture changes are rolled back; identity sequences may advance.
-- Each test checks its expected SQLSTATE, message/constraint and failure phase.
-- If execution stops with an unexpected error, execute ROLLBACK.

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET CONSTRAINTS ALL DEFERRED;

DO $$
DECLARE
    v_tag TEXT := 'HF43 fixture ' || txid_current()::TEXT;
    v_country VARCHAR(3);
    v_ceo INTEGER;
    v_manager_a INTEGER;
    v_manager_b INTEGER;
    v_employee_a INTEGER;
    v_employee_b INTEGER;
    v_former INTEGER;
    v_category INTEGER;
    v_product INTEGER;
    v_supplier INTEGER;
    v_customer INTEGER;
    v_shipper INTEGER;
    v_order INTEGER;
    v_case RECORD;
    v_statement TEXT;
    v_state TEXT;
    v_message TEXT;
    v_constraint TEXT;
    v_phase TEXT;
    v_passed INTEGER := 0;
BEGIN
    IF EXISTS (SELECT 1 FROM erp.employees) THEN
        RAISE EXCEPTION
            'HF43 tests require an empty employees table. Use a dedicated test database.';
    END IF;

    SELECT country_code INTO v_country
    FROM erp.countries
    ORDER BY country_code
    LIMIT 1;

    IF NOT FOUND THEN
        INSERT INTO erp.countries (country_code, country_name)
        VALUES ('BRA', 'Brazil')
        RETURNING country_code INTO v_country;
    END IF;

    -- P01: No active workforce means no CEO is required.
    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date,
        termination_date, country_code
    )
    VALUES (
        v_tag, 'Former', 'Analyst', DATE '1990-01-01', DATE '2020-01-01',
        DATE '2024-01-01', v_country
    )
    RETURNING employee_id INTO v_former;

    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    RAISE NOTICE 'PASS P01: former employee without an active workforce or CEO';
    v_passed := v_passed + 1;

    -- P02: Create a valid active workforce and a complete pending order.
    INSERT INTO erp.employees (
        first_name, last_name, job_title, is_ceo, birth_date, hire_date, country_code
    )
    VALUES (v_tag, 'CEO', 'CEO', TRUE, DATE '1970-01-01', DATE '2000-01-01', v_country)
    RETURNING employee_id INTO v_ceo;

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

    INSERT INTO erp.employee_supervisors (employee_id, supervisor_id)
    VALUES (v_manager_a, v_ceo), (v_manager_b, v_ceo),
           (v_employee_a, v_manager_a), (v_employee_b, v_manager_b);

    INSERT INTO erp.categories (category_name)
    VALUES (v_tag || ' Category') RETURNING category_id INTO v_category;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' Product', v_category, 10.00, 100)
    RETURNING product_id INTO v_product;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag || ' Supplier', v_country) RETURNING supplier_id INTO v_supplier;

    INSERT INTO erp.product_suppliers (product_id, supplier_id)
    VALUES (v_product, v_supplier);

    INSERT INTO erp.customers (customer_name, phone, country_code)
    VALUES (v_tag || ' Customer', '00000000000', v_country)
    RETURNING customer_id INTO v_customer;

    INSERT INTO erp.shippers (shipper_name, country_code)
    VALUES (v_tag || ' Shipper', v_country) RETURNING shipper_id INTO v_shipper;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_employee_a, erp.fn_business_date(), 5.00,
        v_tag || ' Recipient', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_order;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order, v_product, 10.00, 1);

    INSERT INTO erp.order_shippers (order_id, shipper_id)
    VALUES (v_order, v_shipper);

    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    RAISE NOTICE 'PASS P02: CEO-led acyclic hierarchy and valid order assignment';
    v_passed := v_passed + 1;

    -- Each row describes a test. A NULL expected SQLSTATE means success.
    -- A subtransaction restores the fixtures after each test.
    FOR v_case IN
        SELECT *
        FROM (VALUES
            (
                'N01', 'Insert a second CEO',
                ARRAY[
                    format($sql$INSERT INTO erp.employees (first_name, last_name, job_title, is_ceo, birth_date, hire_date, country_code) VALUES (%L, 'New CEO', 'CEO', TRUE, DATE '1980-01-01', DATE '2010-01-01', %L)$sql$, v_tag || ' Second CEO', v_country)
                ],
                '23505', NULL::TEXT, 'uq_employees_single_ceo', 'DML'
            ),
            (
                'N02', 'Promote an employee without clearing existing CEO',
                ARRAY[
                    format($sql$UPDATE erp.employees SET is_ceo = TRUE WHERE employee_id = %s$sql$, v_manager_a)
                ],
                '23505', NULL::TEXT, 'uq_employees_single_ceo', 'DML'
            ),
            (
                'N03', 'Leave an active workforce with no CEO',
                ARRAY[
                    format($sql$UPDATE erp.employees SET is_ceo = FALSE WHERE employee_id = %s$sql$, v_ceo),
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_ceo, v_manager_a)
                ],
                '23514', '^An active workforce must have exactly one CEO[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N04', 'Assign a supervisor to the CEO',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_ceo, v_manager_a)
                ],
                '23514', '^CEO [0-9]+ cannot have a supervisor [(]found [0-9]+[)][.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N05', 'Self-supervision',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_manager_a, v_manager_a)
                ],
                '23514', NULL::TEXT, 'chk_employee_supervisors_self_reference', 'DML'
            ),
            (
                'N06', 'Two-employee reporting cycle',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_manager_a, v_employee_a)
                ],
                '23514', '^Circular reporting relationship detected for employee [0-9]+[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N07', 'Three-employee indirect reporting cycle',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_manager_a, v_employee_b),
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_b, v_employee_a)
                ],
                '23514', '^Circular reporting relationship detected for employee [0-9]+[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N08', 'Former employee reports to an active employee',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_former, v_ceo)
                ],
                '23514', '^Reporting relationship [(][0-9]+ -> [0-9]+[)] must connect two active employees[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N09', 'Former employee supervises an active employee with another valid supervisor',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_former)
                ],
                '23514', '^Reporting relationship [(][0-9]+ -> [0-9]+[)] must connect two active employees[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N10', 'Remove the only supervisor of an active non-CEO',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_employee_a, v_manager_a)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N11', 'Terminate a supervisor but leave obsolete incoming reporting link',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_manager_a, v_ceo),
                    format($sql$UPDATE erp.employees SET termination_date = erp.fn_business_date() WHERE employee_id = %s$sql$, v_manager_a)
                ],
                '23514', '^Reporting relationship [(][0-9]+ -> [0-9]+[)] must connect two active employees[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N12', 'Terminate a supervisor without replacing sole supervisor of reports',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_manager_a, v_ceo),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_employee_a, v_manager_a),
                    format($sql$UPDATE erp.employees SET termination_date = erp.fn_business_date() WHERE employee_id = %s$sql$, v_manager_a)
                ],
                '23514', '^Active non-CEO employee [0-9]+ must have at least one active direct supervisor[.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N13', 'Terminate the CEO without clearing the CEO role',
                ARRAY[
                    format($sql$UPDATE erp.employees SET termination_date = erp.fn_business_date() WHERE employee_id = %s$sql$, v_ceo)
                ],
                '23514', NULL::TEXT, 'chk_employees_ceo_active', 'DML'
            ),
            (
                'N14', 'Incomplete CEO succession: replacement still reports to former CEO',
                ARRAY[
                    format($sql$UPDATE erp.employees SET is_ceo = FALSE WHERE employee_id = %s$sql$, v_ceo),
                    format($sql$UPDATE erp.employees SET is_ceo = TRUE WHERE employee_id = %s$sql$, v_manager_a),
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_ceo, v_manager_a)
                ],
                '23514', '^CEO [0-9]+ cannot have a supervisor [(]found [0-9]+[)][.]$', NULL::TEXT, 'VALIDATION'
            ),
            (
                'N15', 'Physically delete an unreferenced former employee',
                ARRAY[
                    format($sql$DELETE FROM erp.employees WHERE employee_id = %s$sql$, v_former)
                ],
                '23514', '^Employee [0-9]+ cannot be deleted[.] Record an effective termination instead[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N16', 'Physically delete an active employee',
                ARRAY[
                    format($sql$DELETE FROM erp.employees WHERE employee_id = %s$sql$, v_employee_b)
                ],
                '23514', '^Employee [0-9]+ cannot be deleted[.] Record an effective termination instead[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N17', 'Reactivate a former employee',
                ARRAY[
                    format($sql$UPDATE erp.employees SET termination_date = NULL WHERE employee_id = %s$sql$, v_former)
                ],
                '23514', '^Former employee [0-9]+ cannot be reactivated[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N18', 'Change an identity employee identifier using DEFAULT',
                ARRAY[
                    format($sql$UPDATE erp.employees SET employee_id = DEFAULT WHERE employee_id = %s$sql$, v_former)
                ],
                '23514', '^Employee identifier [0-9]+ cannot be changed[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N19', 'Future birth date',
                ARRAY[
                    format($sql$UPDATE erp.employees SET birth_date = erp.fn_business_date() + 1 WHERE employee_id = %s$sql$, v_employee_b)
                ],
                '23514', '^Birth date cannot be in the future[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N20', 'Future hiring date',
                ARRAY[
                    format($sql$UPDATE erp.employees SET hire_date = erp.fn_business_date() + 1 WHERE employee_id = %s$sql$, v_employee_b)
                ],
                '23514', '^Hire date cannot be in the future[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N21', 'Future termination date',
                ARRAY[
                    format($sql$UPDATE erp.employees SET termination_date = erp.fn_business_date() + 1 WHERE employee_id = %s$sql$, v_employee_b)
                ],
                '23514', '^Termination date cannot be in the future[.]$', NULL::TEXT, 'DML'
            ),
            (
                'N22', 'Hire one day before sixteenth birthday',
                ARRAY[
                    format($sql$UPDATE erp.employees SET birth_date = DATE '2008-02-29', hire_date = DATE '2024-02-28' WHERE employee_id = %s$sql$, v_employee_b)
                ],
                '23514', NULL::TEXT, 'chk_employees_minimum_hire_age', 'DML'
            ),
            (
                'N23', 'Termination before hiring date',
                ARRAY[
                    format($sql$UPDATE erp.employees SET termination_date = hire_date - 1 WHERE employee_id = %s$sql$, v_employee_b)
                ],
                '23514', NULL::TEXT, 'chk_employees_termination_date', 'DML'
            ),
            (
                'N24', 'New order assigned to a former employee',
                ARRAY[
                    format($sql$INSERT INTO erp.orders (customer_id, employee_id, order_date, freight_cost, delivery_recipient, delivery_address, delivery_country_code, delivery_city) VALUES (%s, %s, erp.fn_business_date(), 5.00, %L, 'Test address', %L, 'Test city')$sql$, v_customer, v_former, v_tag || ' Inactive assignment', v_country)
                ],
                '23514', '^New order assignments require an active employee [(]employee [0-9]+ is inactive[)][.]$', NULL::TEXT, 'DML'
            ),
            (
                'N25', 'Reassign an existing order to a former employee',
                ARRAY[
                    format($sql$UPDATE erp.orders SET employee_id = %s WHERE order_id = %s$sql$, v_former, v_order)
                ],
                '23514', '^New order assignments require an active employee [(]employee [0-9]+ is inactive[)][.]$', NULL::TEXT, 'DML'
            ),
            (
                'P03', 'Multiple active direct supervisors',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P04', 'Valid deeper hierarchy with multiple paths to CEO',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_manager_a, v_manager_b),
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P05', 'CEO succession with former CEO remaining active',
                ARRAY[
                    format($sql$UPDATE erp.employees SET is_ceo = FALSE WHERE employee_id = %s$sql$, v_ceo),
                    format($sql$UPDATE erp.employees SET is_ceo = TRUE WHERE employee_id = %s$sql$, v_manager_a),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_manager_a, v_ceo),
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_ceo, v_manager_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P06', 'CEO succession with former CEO leaving',
                ARRAY[
                    format($sql$UPDATE erp.employees SET is_ceo = FALSE, termination_date = erp.fn_business_date() WHERE employee_id = %s$sql$, v_ceo),
                    format($sql$UPDATE erp.employees SET is_ceo = TRUE WHERE employee_id = %s$sql$, v_manager_a),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_manager_a, v_ceo),
                    format($sql$UPDATE erp.employee_supervisors SET supervisor_id = %s WHERE supervisor_id = %s$sql$, v_manager_a, v_ceo)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P07', 'Terminate a supervisor after redirecting reports and removing links',
                ARRAY[
                    format($sql$INSERT INTO erp.employee_supervisors (employee_id, supervisor_id) VALUES (%s, %s)$sql$, v_employee_a, v_manager_b),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_employee_a, v_manager_a),
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_manager_a, v_ceo),
                    format($sql$UPDATE erp.employees SET termination_date = erp.fn_business_date() WHERE employee_id = %s$sql$, v_manager_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P08', 'Terminate order owner and preserve historical employee reference',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id = %s AND supervisor_id = %s$sql$, v_employee_a, v_manager_a),
                    format($sql$UPDATE erp.employees SET termination_date = erp.fn_business_date() WHERE employee_id = %s$sql$, v_employee_a),
                    format($sql$UPDATE erp.orders SET delivery_city = 'Corrected city', employee_id = employee_id WHERE order_id = %s$sql$, v_order)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P09', 'Reassign an order to another active employee',
                ARRAY[
                    format($sql$UPDATE erp.orders SET employee_id = %s WHERE order_id = %s$sql$, v_manager_b, v_order)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P10', 'Hire exactly on sixteenth birthday of leap-day employee',
                ARRAY[
                    format($sql$UPDATE erp.employees SET birth_date = DATE '2008-02-29', hire_date = DATE '2024-02-29' WHERE employee_id = %s$sql$, v_employee_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P11', 'Correct an effective termination date without reactivation',
                ARRAY[
                    format($sql$UPDATE erp.employees SET termination_date = DATE '2024-01-02' WHERE employee_id = %s$sql$, v_former)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            ),
            (
                'P12', 'Terminate entire fixture workforce without deleting records',
                ARRAY[
                    format($sql$DELETE FROM erp.employee_supervisors WHERE employee_id IN (%s, %s, %s, %s, %s)$sql$, v_ceo, v_manager_a, v_manager_b, v_employee_a, v_employee_b),
                    format($sql$UPDATE erp.employees SET is_ceo = FALSE, termination_date = erp.fn_business_date() WHERE employee_id IN (%s, %s, %s, %s, %s)$sql$, v_ceo, v_manager_a, v_manager_b, v_employee_a, v_employee_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT
            )
        ) AS tests (
            test_id, description, statements, expected_state,
            expected_message, expected_constraint, expected_phase
        )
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
                RAISE EXCEPTION 'Expected rejection, but operation succeeded.';
            END IF;

            -- Check the historical outcome explicitly, rather than just
            -- accepting the absence of an error.
            IF v_case.test_id = 'P08' AND NOT EXISTS (
                SELECT 1
                FROM erp.orders AS o
                JOIN erp.employees AS e ON e.employee_id = o.employee_id
                WHERE o.order_id = v_order
                    AND e.employee_id = v_employee_a
                    AND e.termination_date IS NOT NULL
                    AND o.delivery_city = 'Corrected city'
            ) THEN
                RAISE EXCEPTION 'Historical order reference was not preserved.';
            END IF;

            IF v_case.test_id = 'P06' AND NOT EXISTS (
                SELECT 1 FROM erp.employees
                WHERE employee_id = v_ceo
                    AND NOT is_ceo
                    AND termination_date IS NOT NULL
            ) THEN
                RAISE EXCEPTION 'Former CEO record was not retained.';
            END IF;

            IF v_case.test_id = 'P12' AND (
                EXISTS (SELECT 1 FROM erp.employees WHERE termination_date IS NULL)
                OR EXISTS (SELECT 1 FROM erp.employees WHERE is_ceo)
                OR EXISTS (SELECT 1 FROM erp.employee_supervisors)
                OR (SELECT COUNT(*) FROM erp.employees) <> 6
                OR NOT EXISTS (
                    SELECT 1 FROM erp.orders
                    WHERE order_id = v_order AND employee_id = v_employee_a
                )
            ) THEN
                RAISE EXCEPTION 'Empty active workforce or retained history is inconsistent.';
            END IF;

            -- Intentional rollback after every successful positive test.
            RAISE EXCEPTION 'HF43 positive test rollback' USING ERRCODE = 'P4343';

        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS
                    v_state = RETURNED_SQLSTATE,
                    v_message = MESSAGE_TEXT,
                    v_constraint = CONSTRAINT_NAME;

                IF v_case.expected_state IS NULL
                    AND v_state = 'P4343'
                    AND v_message = 'HF43 positive test rollback'
                THEN
                    RAISE NOTICE 'PASS %: %', v_case.test_id, v_case.description;

                ELSIF v_case.expected_state IS NOT NULL
                    AND v_state = v_case.expected_state
                    AND v_phase = v_case.expected_phase
                    AND (
                        v_case.expected_message IS NULL
                        OR v_message ~ v_case.expected_message
                    )
                    AND (
                        v_case.expected_constraint IS NULL
                        OR v_constraint = v_case.expected_constraint
                    )
                THEN
                    RAISE NOTICE 'PASS %: % | % | %',
                        v_case.test_id, v_case.description, v_state, v_message;

                ELSE
                    RAISE EXCEPTION 'FAIL %: % | phase=% | SQLSTATE=% | constraint=% | %',
                        v_case.test_id, v_case.description, v_phase,
                        v_state, v_constraint, v_message;
                END IF;
        END;

        v_passed := v_passed + 1;
        SET CONSTRAINTS ALL DEFERRED;
    END LOOP;

    RAISE NOTICE 'HF43 functional suite: %/% passed.', v_passed, 37;
    RAISE NOTICE 'All test fixtures will be rolled back.';
END;
$$;

ROLLBACK;
