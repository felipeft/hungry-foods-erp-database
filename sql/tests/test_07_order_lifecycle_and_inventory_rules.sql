-- HF-44: Order lifecycle and inventory integration tests
-- Prerequisite: apply 07_create_order_lifecycle_and_inventory_rules.sql.
-- Execute as the table owner in a development/test database.
-- The outer transaction and per-case subtransactions roll back all fixtures.
-- Identity sequences may advance. The suite is fail-fast.
-- On an unexpected error, execute ROLLBACK.

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET CONSTRAINTS ALL DEFERRED;

DO $$
DECLARE
    v_tag TEXT := 'HF44 fixture ' || txid_current()::TEXT;
    v_country VARCHAR(3);
    v_ceo INTEGER;
    v_category INTEGER;
    v_supplier INTEGER;
    v_prod_a INTEGER;
    v_prod_b INTEGER;
    v_prod_c INTEGER;
    v_customer INTEGER;
    v_shipper_a INTEGER;
    v_shipper_b INTEGER;
    v_order_a INTEGER;
    v_order_b INTEGER;
    v_dispatched INTEGER;
    v_cancelled INTEGER;
    v_line_a1 INTEGER;
    v_line_a2 INTEGER;
    v_line_b INTEGER;
    v_line_dispatched INTEGER;
    v_line_cancelled INTEGER;
    v_case RECORD;
    v_statement TEXT;
    v_state TEXT;
    v_message TEXT;
    v_constraint TEXT;
    v_phase TEXT;
    v_stock_a INTEGER;
    v_stock_b INTEGER;
    v_stock_c INTEGER;
    v_check BOOLEAN;
    v_passed INTEGER := 0;
BEGIN
    -- Reuse an existing country/CEO without modifying them, or create
    -- rollback-only fixtures. Generated identifiers are never hard-coded.
    SELECT country_code INTO v_country
    FROM erp.countries ORDER BY country_code LIMIT 1;

    IF NOT FOUND THEN
        INSERT INTO erp.countries (country_code, country_name)
        VALUES ('BRA', 'Brazil') RETURNING country_code INTO v_country;
    END IF;

    SELECT employee_id INTO v_ceo
    FROM erp.employees
    WHERE is_ceo AND termination_date IS NULL
    ORDER BY employee_id LIMIT 1;

    IF NOT FOUND THEN
        INSERT INTO erp.employees (
            first_name, last_name, job_title, is_ceo, birth_date, hire_date, country_code
        )
        VALUES (v_tag, 'CEO', 'CEO', TRUE, DATE '1970-01-01', DATE '2000-01-01', v_country)
        RETURNING employee_id INTO v_ceo;
    END IF;

    INSERT INTO erp.categories (category_name)
    VALUES (v_tag || ' Category') RETURNING category_id INTO v_category;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag || ' Supplier', v_country) RETURNING supplier_id INTO v_supplier;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' Product A', v_category, 10.00, 20)
    RETURNING product_id INTO v_prod_a;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' Product B', v_category, 15.00, 10)
    RETURNING product_id INTO v_prod_b;

    INSERT INTO erp.products (
        product_name, category_id, unit_price, units_in_stock, is_discontinued
    )
    VALUES (v_tag || ' Product C', v_category, 20.00, 4, TRUE)
    RETURNING product_id INTO v_prod_c;

    INSERT INTO erp.product_suppliers (product_id, supplier_id)
    VALUES (v_prod_a, v_supplier), (v_prod_b, v_supplier), (v_prod_c, v_supplier);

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
    VALUES (
        v_customer, v_ceo, erp.fn_business_date() - 1, 5.00,
        v_tag || ' Pending A', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_order_a;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_ceo, erp.fn_business_date() - 1, 5.00,
        v_tag || ' Pending B', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_order_b;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_ceo, erp.fn_business_date() - 1, 5.00,
        v_tag || ' To dispatch', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_dispatched;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_ceo, erp.fn_business_date() - 1, 5.00,
        v_tag || ' To cancel', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_cancelled;

    -- Repeated product lines are inserted in one statement.
    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order_a, v_prod_a, 10.00, 2),
           (v_order_a, v_prod_a, 10.00, 3);

    SELECT order_detail_id INTO STRICT v_line_a1
    FROM erp.order_details WHERE order_id = v_order_a AND quantity = 2;

    SELECT order_detail_id INTO STRICT v_line_a2
    FROM erp.order_details WHERE order_id = v_order_a AND quantity = 3;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order_b, v_prod_b, 15.00, 2)
    RETURNING order_detail_id INTO v_line_b;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_dispatched, v_prod_c, 20.00, 1)
    RETURNING order_detail_id INTO v_line_dispatched;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_cancelled, v_prod_b, 15.00, 1)
    RETURNING order_detail_id INTO v_line_cancelled;

    INSERT INTO erp.order_shippers (order_id, shipper_id)
    VALUES (v_order_a, v_shipper_a), (v_order_b, v_shipper_b),
           (v_dispatched, v_shipper_a), (v_cancelled, v_shipper_b);

    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    IF (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_a) <> 15
        OR (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_b) <> 7
        OR (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_c) <> 3
    THEN
        RAISE EXCEPTION 'FAIL P01: initial stock allocation is incorrect.';
    END IF;

    RAISE NOTICE 'PASS P01: accept repeated lines and multiple products | stock A=15, B=7, C=3';
    v_passed := v_passed + 1;

    -- Create terminal fixtures and establish the baseline for all cases.
    UPDATE erp.orders SET ship_date = erp.fn_business_date()
    WHERE order_id = v_dispatched;

    UPDATE erp.orders SET cancel_date = erp.fn_business_date()
    WHERE order_id = v_cancelled;

    SET CONSTRAINTS ALL IMMEDIATE;
    SET CONSTRAINTS ALL DEFERRED;

    IF (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_a) <> 15
        OR (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_b) <> 8
        OR (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_c) <> 3
        OR NOT EXISTS (
            SELECT 1 FROM erp.orders
            WHERE order_id = v_dispatched AND ship_date IS NOT NULL AND cancel_date IS NULL
        )
        OR NOT EXISTS (
            SELECT 1 FROM erp.orders
            WHERE order_id = v_cancelled AND cancel_date IS NOT NULL AND ship_date IS NULL
        )
        OR NOT EXISTS (SELECT 1 FROM erp.order_details WHERE order_detail_id = v_line_cancelled)
        OR NOT EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id = v_cancelled)
    THEN
        RAISE EXCEPTION 'FAIL P02: initial dispatch or cancellation is incorrect.';
    END IF;

    RAISE NOTICE 'PASS P02: dispatch does not deduct; cancellation restores and preserves history | stock A=15, B=8, C=3';
    v_passed := v_passed + 1;

    -- Baseline for each case: A=15, B=8, C=3.
    -- Negative cases assert SQLSTATE, error message/constraint and failure phase.
    -- Positive cases assert exact balances and optional record-state checks.
    FOR v_case IN
        SELECT *
        FROM (VALUES
            (
                'P03', 'Add a repeated product line',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, discount_percentage, quantity) VALUES (%s, %s, 10.00, 0, 2)$sql$, v_order_a, v_prod_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                13, 8, 3, NULL::TEXT
            ),
            (
                'P04', 'Increase a pending quantity by its net difference',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 5 WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                12, 8, 3, NULL::TEXT
            ),
            (
                'P05', 'Decrease a pending quantity by its net difference',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 1 WHERE order_detail_id = %s$sql$, v_line_a2)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                17, 8, 3, NULL::TEXT
            ),
            (
                'P06', 'Aggregate multiple line updates in the same statement',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 4 WHERE order_id = %s$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                12, 8, 3, NULL::TEXT
            ),
            (
                'P07', 'Net-zero quantity redistribution with no available stock',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, -15, 'Test adjustment')$sql$, v_prod_a),
                    format($sql$UPDATE erp.order_details SET quantity = CASE WHEN order_detail_id = %s THEN 4 ELSE 1 END WHERE order_id = %s$sql$, v_line_a1, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                0, 8, 3, format($sql$SELECT SUM(quantity) = 5 FROM erp.order_details WHERE order_id = %s$sql$, v_order_a)
            ),
            (
                'P08', 'Change product on existing line',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET product_id = %s WHERE order_detail_id = %s$sql$, v_prod_b, v_line_a1)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                17, 6, 3, NULL::TEXT
            ),
            (
                'P09', 'Swap equal allocations between products in one statement',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET product_id = CASE WHEN order_detail_id = %s THEN %s ELSE %s END WHERE order_detail_id IN (%s, %s)$sql$, v_line_a1, v_prod_b, v_prod_a, v_line_a1, v_line_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 3, NULL::TEXT
            ),
            (
                'P10', 'Delete one of several order lines',
                ARRAY[
                    format($sql$DELETE FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                17, 8, 3, NULL::TEXT
            ),
            (
                'P11', 'Move a line between pending orders without changing stock',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET order_id = %s WHERE order_detail_id = %s$sql$, v_order_b, v_line_a1)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 3, NULL::TEXT
            ),
            (
                'P12', 'Price and discount changes do not affect stock',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET unit_price = 99.99, discount_percentage = 100 WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 3, NULL::TEXT
            ),
            (
                'P13', 'Sell discontinued product with full discount',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, discount_percentage, quantity) VALUES (%s, %s, 10.00, 100, 2)$sql$, v_order_a, v_prod_c)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 1, NULL::TEXT
            ),
            (
                'P14', 'Allocate the full remaining available stock',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, discount_percentage, quantity) VALUES (%s, %s, 10.00, 0, 15)$sql$, v_order_a, v_prod_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                0, 8, 3, NULL::TEXT
            ),
            (
                'P15', 'Carrier and header edits do not affect stock',
                ARRAY[
                    format($sql$INSERT INTO erp.order_shippers (order_id, shipper_id) VALUES (%s, %s)$sql$, v_order_a, v_shipper_b),
                    format($sql$UPDATE erp.orders SET delivery_city = 'New city', freight_cost = 0 WHERE order_id = %s$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 3, NULL::TEXT
            ),
            (
                'P16', 'Dispatch pending order without a second deduction',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 3, format($sql$SELECT EXISTS (SELECT 1 FROM erp.orders WHERE order_id = %s AND ship_date IS NOT NULL) AND (SELECT COUNT(*) FROM erp.order_details WHERE order_id = %s) = 2 AND EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id = %s)$sql$, v_order_a, v_order_a, v_order_a)
            ),
            (
                'P17', 'Cancel pending order and restore repeated lines once',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                20, 8, 3, format($sql$SELECT EXISTS (SELECT 1 FROM erp.orders WHERE order_id = %s AND cancel_date IS NOT NULL) AND (SELECT COUNT(*) FROM erp.order_details WHERE order_id = %s) = 2 AND EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id = %s)$sql$, v_order_a, v_order_a, v_order_a)
            ),
            (
                'P18', 'Cancel multiple pending orders in one statement',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = erp.fn_business_date() WHERE order_id IN (%s, %s)$sql$, v_order_a, v_order_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                20, 10, 3, NULL::TEXT
            ),
            (
                'P19', 'Edit allocation then cancel using current quantities',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 5 WHERE order_detail_id = %s$sql$, v_line_a1),
                    format($sql$UPDATE erp.orders SET cancel_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                20, 8, 3, format($sql$SELECT EXISTS (SELECT 1 FROM erp.orders WHERE order_id = %s AND cancel_date IS NOT NULL) AND (SELECT COUNT(*) FROM erp.order_details WHERE order_id = %s) = 2 AND EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id = %s)$sql$, v_order_a, v_order_a, v_order_a)
            ),
            (
                'P20', 'Administrative pending deletion cascades and restores once',
                ARRAY[
                    format($sql$SELECT erp.fn_delete_erroneous_pending_order(%s, 'Erroneous test order')$sql$, v_order_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                20, 8, 3, format($sql$SELECT NOT EXISTS (SELECT 1 FROM erp.orders WHERE order_id = %s) AND NOT EXISTS (SELECT 1 FROM erp.order_details WHERE order_id = %s) AND NOT EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id = %s)$sql$, v_order_a, v_order_a, v_order_a)
            ),
            (
                'P21', 'Owner deletes multiple pending orders with cascades',
                ARRAY[
                    format($sql$DELETE FROM erp.orders WHERE order_id IN (%s, %s)$sql$, v_order_a, v_order_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                20, 10, 3, format($sql$SELECT NOT EXISTS (SELECT 1 FROM erp.orders WHERE order_id IN (%s, %s)) AND NOT EXISTS (SELECT 1 FROM erp.order_details WHERE order_id IN (%s, %s)) AND NOT EXISTS (SELECT 1 FROM erp.order_shippers WHERE order_id IN (%s, %s))$sql$, v_order_a, v_order_b, v_order_a, v_order_b, v_order_a, v_order_b)
            ),
            (
                'P22', 'Controlled stock replenishment',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, 7, 'Test adjustment')$sql$, v_prod_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                22, 8, 3, NULL::TEXT
            ),
            (
                'P23', 'Controlled negative stock correction',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, -3, 'Test adjustment')$sql$, v_prod_b)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 5, 3, NULL::TEXT
            ),
            (
                'P24', 'Catalog price change does not alter stored sale price',
                ARRAY[
                    format($sql$UPDATE erp.products SET unit_price = 77.00 WHERE product_id = %s$sql$, v_prod_a)
                ],
                NULL::TEXT, NULL::TEXT, NULL::TEXT, NULL::TEXT,
                15, 8, 3, format($sql$SELECT unit_price = 10.00 FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_a1)
            ),
            (
                'N01', 'Single line exceeds available stock',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, discount_percentage, quantity) VALUES (%s, %s, 10.00, 0, 16)$sql$, v_order_a, v_prod_a)
                ],
                '23514', '^Insufficient stock for product [0-9]+: available [0-9]+, requested [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N02', 'Repeated product lines exceed stock in aggregate',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity) VALUES (%s, %s, 10.00, 8), (%s, %s, 10.00, 8)$sql$, v_order_a, v_prod_a, v_order_a, v_prod_a)
                ],
                '23514', '^Insufficient stock for product [0-9]+: available [0-9]+, requested [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N03', 'Multi-product allocation fails after an earlier product adjustment',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity) VALUES (%s, %s, 10.00, 1), (%s, %s, 15.00, 9)$sql$, v_order_a, v_prod_a, v_order_a, v_prod_b)
                ],
                '23514', '^Insufficient stock for product [0-9]+: available [0-9]+, requested [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N04', 'Quantity increase exceeds available stock',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 18 WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                '23514', '^Insufficient stock for product [0-9]+: available [0-9]+, requested [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N05', 'Change product to insufficient inventory',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET product_id = %s, quantity = 4 WHERE order_detail_id = %s$sql$, v_prod_c, v_line_a1)
                ],
                '23514', '^Insufficient stock for product [0-9]+: available [0-9]+, requested [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N06', 'Delete last line of existing pending order',
                ARRAY[
                    format($sql$DELETE FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_b)
                ],
                '23514', '^Order [0-9]+ must have at least one order line[.]$', NULL::TEXT, 'VALIDATION',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N07', 'Delete last carrier of existing pending order',
                ARRAY[
                    format($sql$DELETE FROM erp.order_shippers WHERE order_id = %s$sql$, v_order_b)
                ],
                '23514', '^Order [0-9]+ must have at least one shipper[.]$', NULL::TEXT, 'VALIDATION',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N08', 'Cancel a cancelled order again',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_cancelled)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N09', 'Dispatch a dispatched order again',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_dispatched)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N10', 'Cancel a dispatched order',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_dispatched)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N11', 'Dispatch a cancelled order',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_cancelled)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N12', 'Reopen a cancelled order',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = NULL WHERE order_id = %s$sql$, v_cancelled)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N13', 'Reopen a dispatched order',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = NULL WHERE order_id = %s$sql$, v_dispatched)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N14', 'Edit terminal order header',
                ARRAY[
                    format($sql$UPDATE erp.orders SET freight_cost = 20 WHERE order_id = %s$sql$, v_dispatched)
                ],
                '23514', '^Terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N15', 'Directly delete a dispatched order',
                ARRAY[
                    format($sql$DELETE FROM erp.orders WHERE order_id = %s$sql$, v_dispatched)
                ],
                '23514', '^Terminal order [0-9]+ cannot be deleted[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N16', 'Administratively delete a cancelled order',
                ARRAY[
                    format($sql$SELECT erp.fn_delete_erroneous_pending_order(%s, 'Erroneous test order')$sql$, v_cancelled)
                ],
                '23514', '^Terminal order [0-9]+ cannot be deleted[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N17', 'Insert a line into a dispatched order',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, discount_percentage, quantity) VALUES (%s, %s, 10.00, 0, 1)$sql$, v_dispatched, v_prod_a)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N18', 'Update a dispatched order line',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 2 WHERE order_detail_id = %s$sql$, v_line_dispatched)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N19', 'Delete a dispatched order line',
                ARRAY[
                    format($sql$DELETE FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_dispatched)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N20', 'Insert a line into a cancelled order',
                ARRAY[
                    format($sql$INSERT INTO erp.order_details (order_id, product_id, unit_price, discount_percentage, quantity) VALUES (%s, %s, 10.00, 0, 1)$sql$, v_cancelled, v_prod_a)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N21', 'Update a cancelled order line',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 2 WHERE order_detail_id = %s$sql$, v_line_cancelled)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N22', 'Delete a cancelled order line',
                ARRAY[
                    format($sql$DELETE FROM erp.order_details WHERE order_detail_id = %s$sql$, v_line_cancelled)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N23', 'Move pending line to terminal order',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET order_id = %s WHERE order_detail_id = %s$sql$, v_cancelled, v_line_a1)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N24', 'Move terminal line to pending order',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET order_id = %s WHERE order_detail_id = %s$sql$, v_order_a, v_line_dispatched)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N25', 'Insert carrier on a terminal order',
                ARRAY[
                    format($sql$INSERT INTO erp.order_shippers (order_id, shipper_id) VALUES (%s, %s)$sql$, v_dispatched, v_shipper_b)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N26', 'Update carrier on a terminal order',
                ARRAY[
                    format($sql$UPDATE erp.order_shippers SET shipper_id = %s WHERE order_id = %s$sql$, v_shipper_a, v_cancelled)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N27', 'Delete carrier on a terminal order',
                ARRAY[
                    format($sql$DELETE FROM erp.order_shippers WHERE order_id = %s$sql$, v_cancelled)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N28', 'Move pending carrier to terminal order',
                ARRAY[
                    format($sql$UPDATE erp.order_shippers SET order_id = %s WHERE order_id = %s$sql$, v_cancelled, v_order_a)
                ],
                '23514', '^Children of terminal order [0-9]+ cannot be modified[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N29', 'New order cannot begin dispatched',
                ARRAY[
                    format($sql$INSERT INTO erp.orders (customer_id, employee_id, order_date, ship_date, freight_cost, delivery_recipient, delivery_address, delivery_country_code, delivery_city) VALUES (%s, %s, erp.fn_business_date(), erp.fn_business_date(), 0, 'Invalid order', 'Test address', %L, 'Test city')$sql$, v_customer, v_ceo, v_country)
                ],
                '23514', '^New orders must start in the pending state[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N30', 'Future order date',
                ARRAY[
                    format($sql$UPDATE erp.orders SET order_date = erp.fn_business_date() + 1 WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', '^Order date cannot be in the future[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N31', 'Future dispatch date',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = erp.fn_business_date() + 1 WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', '^Dispatch date cannot be in the future[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N32', 'Future cancellation date',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = erp.fn_business_date() + 1 WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', '^Cancellation date cannot be in the future[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N33', 'Dispatch before order date',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = order_date - 1 WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', NULL::TEXT, 'chk_orders_ship_date', 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N34', 'Cancellation before order date',
                ARRAY[
                    format($sql$UPDATE erp.orders SET cancel_date = order_date - 1 WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', NULL::TEXT, 'chk_orders_cancel_date', 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N35', 'Dispatch and cancellation simultaneously',
                ARRAY[
                    format($sql$UPDATE erp.orders SET ship_date = erp.fn_business_date(), cancel_date = erp.fn_business_date() WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', NULL::TEXT, 'chk_orders_terminal_dates', 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N36', 'Change order identifier',
                ARRAY[
                    format($sql$UPDATE erp.orders SET order_id = DEFAULT WHERE order_id = %s$sql$, v_order_a)
                ],
                '23514', '^Order identifier [0-9]+ cannot be changed[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N37', 'Change line identifier',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET order_detail_id = DEFAULT WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                '23514', '^Order line identifier [0-9]+ cannot be changed[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N38', 'Zero line quantity',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = 0 WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                '23514', NULL::TEXT, 'chk_order_details_quantity', 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N39', 'Negative line quantity',
                ARRAY[
                    format($sql$UPDATE erp.order_details SET quantity = -1 WHERE order_detail_id = %s$sql$, v_line_a1)
                ],
                '23514', NULL::TEXT, 'chk_order_details_quantity', 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N40', 'Administrative deletion without reason',
                ARRAY[
                    format($sql$SELECT erp.fn_delete_erroneous_pending_order(%s, '  ')$sql$, v_order_a)
                ],
                '23514', '^An administrative deletion reason is required[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N41', 'Administrative deletion of nonexistent order',
                ARRAY[
                    'SELECT erp.fn_delete_erroneous_pending_order(-1, ''Missing order'')'
                ],
                '23503', '^Order -1 does not exist[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N42', 'Stock correction without reason',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, 1, '  ')$sql$, v_prod_a)
                ],
                '23514', '^A stock adjustment reason is required[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N43', 'Zero stock adjustment',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, 0, 'Test adjustment')$sql$, v_prod_a)
                ],
                '23514', '^Stock adjustment must be nonzero[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N44', 'Fractional stock adjustment',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, 1.5, 'Test adjustment')$sql$, v_prod_a)
                ],
                '23514', '^Stock adjustment must be a finite whole number[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N45', 'Non-finite stock adjustment',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, 'NaN'::NUMERIC, 'Test adjustment')$sql$, v_prod_a)
                ],
                '23514', '^Stock adjustment must be a finite whole number[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N46', 'Negative adjustment exceeds available stock',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, -9, 'Test adjustment')$sql$, v_prod_b)
                ],
                '23514', '^Insufficient stock for product [0-9]+: available [0-9]+, requested [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N47', 'Stock adjustment overflows INTEGER',
                ARRAY[
                    format($sql$SELECT erp.fn_adjust_available_stock(%s, 2147483647, 'Test adjustment')$sql$, v_prod_a)
                ],
                '22003', '^Available stock exceeds INTEGER capacity for product [0-9]+[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            ),
            (
                'N48', 'Adjustment for nonexistent product',
                ARRAY[
                    'SELECT erp.fn_adjust_available_stock(-1, 1, ''Missing product'')'
                ],
                '23503', '^Product -1 does not exist[.]$', NULL::TEXT, 'DML',
                NULL::INTEGER, NULL::INTEGER, NULL::INTEGER, NULL::TEXT
            )
        ) AS tests (
            test_id, description, statements,
            expected_state, expected_message, expected_constraint, expected_phase,
            expected_a, expected_b, expected_c, verify_sql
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

            SELECT units_in_stock INTO STRICT v_stock_a FROM erp.products WHERE product_id = v_prod_a;
            SELECT units_in_stock INTO STRICT v_stock_b FROM erp.products WHERE product_id = v_prod_b;
            SELECT units_in_stock INTO STRICT v_stock_c FROM erp.products WHERE product_id = v_prod_c;

            IF v_stock_a IS DISTINCT FROM v_case.expected_a
                OR v_stock_b IS DISTINCT FROM v_case.expected_b
                OR v_stock_c IS DISTINCT FROM v_case.expected_c
            THEN
                RAISE EXCEPTION 'Unexpected stock: A=%, B=%, C=%; expected A=%, B=%, C=%',
                    v_stock_a, v_stock_b, v_stock_c,
                    v_case.expected_a, v_case.expected_b, v_case.expected_c;
            END IF;

            IF v_case.verify_sql IS NOT NULL THEN
                EXECUTE v_case.verify_sql INTO v_check;

                IF v_check IS DISTINCT FROM TRUE THEN
                    RAISE EXCEPTION 'Expected record-state assertion failed.';
                END IF;
            END IF;

            -- Roll back every positive case to the same valid fixtures.
            RAISE EXCEPTION 'HF44 positive test rollback' USING ERRCODE = 'P4444';

        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS
                    v_state = RETURNED_SQLSTATE,
                    v_message = MESSAGE_TEXT,
                    v_constraint = CONSTRAINT_NAME;

                IF v_case.expected_state IS NULL
                    AND v_state = 'P4444'
                    AND v_message = 'HF44 positive test rollback'
                THEN
                    RAISE NOTICE 'PASS %: % | stock A=%, B=%, C=%',
                        v_case.test_id, v_case.description, v_stock_a, v_stock_b, v_stock_c;

                ELSIF v_case.expected_state IS NOT NULL
                    AND v_state = v_case.expected_state
                    AND v_phase = v_case.expected_phase
                    AND (v_case.expected_message IS NULL OR v_message ~ v_case.expected_message)
                    AND (v_case.expected_constraint IS NULL OR v_constraint = v_case.expected_constraint)
                THEN
                    RAISE NOTICE 'PASS %: % | % | %',
                        v_case.test_id, v_case.description, v_state, v_message;

                ELSE
                    RAISE EXCEPTION 'FAIL %: % | phase=% | SQLSTATE=% | constraint=% | %',
                        v_case.test_id, v_case.description, v_phase,
                        v_state, v_constraint, v_message;
                END IF;
        END;

        -- A rejected or successful test must not leak an inventory or
        -- order change into the next scenario.
        IF (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_a) IS DISTINCT FROM 15
            OR (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_b) IS DISTINCT FROM 8
            OR (SELECT units_in_stock FROM erp.products WHERE product_id = v_prod_c) IS DISTINCT FROM 3
            OR (
                SELECT COUNT(*) FROM erp.orders
                WHERE order_id IN (v_order_a, v_order_b)
                    AND ship_date IS NULL AND cancel_date IS NULL
            ) <> 2
            OR (
                SELECT COUNT(*) FROM erp.order_details
                WHERE order_id IN (v_order_a, v_order_b, v_dispatched, v_cancelled)
            ) <> 5
            OR (
                SELECT COUNT(*) FROM erp.order_shippers
                WHERE order_id IN (v_order_a, v_order_b, v_dispatched, v_cancelled)
            ) <> 4
        THEN
            RAISE EXCEPTION 'FAIL %: test changes leaked into baseline fixtures.', v_case.test_id;
        END IF;

        v_passed := v_passed + 1;
        SET CONSTRAINTS ALL DEFERRED;
    END LOOP;

    RAISE NOTICE 'HF44 functional suite: %/% passed.', v_passed, 72;
    RAISE NOTICE 'All test fixtures will be rolled back.';
END;
$$;

ROLLBACK;
