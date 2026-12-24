-- HF-42: Concurrent minimum participation test
-- Use a development/test database only.
-- DO NOT execute this entire file at once.
-- Run sections 1 to 5 separately, in the specified Query Tool sessions.
-- Section 1 creates committed fixtures. Section 5 removes them.
-- Existing country and CEO records are reused, never modified or deleted.

-- ============================================================
-- 1. SETUP (execute once in either session)
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

DO $$
DECLARE
    v_tag CONSTANT TEXT := '__HF42_CONCURRENCY__';
    v_country VARCHAR(3);
    v_ceo INTEGER;
    v_category INTEGER;
    v_product INTEGER;
    v_supplier INTEGER;
    v_customer INTEGER;
    v_shipper INTEGER;
    v_order INTEGER;
BEGIN
    IF EXISTS (SELECT 1 FROM erp.orders WHERE delivery_recipient = v_tag)
        OR EXISTS (SELECT 1 FROM erp.categories WHERE category_name = v_tag)
        OR EXISTS (SELECT 1 FROM erp.products WHERE product_name = v_tag)
        OR EXISTS (SELECT 1 FROM erp.suppliers WHERE supplier_name = v_tag)
        OR EXISTS (SELECT 1 FROM erp.customers WHERE customer_name = v_tag)
        OR EXISTS (SELECT 1 FROM erp.shippers WHERE shipper_name = v_tag)
        OR EXISTS (SELECT 1 FROM erp.employees WHERE first_name = v_tag)
        OR EXISTS (SELECT 1 FROM erp.countries WHERE country_name = v_tag)
    THEN
        RAISE EXCEPTION 'HF42 concurrency fixture already exists. Inspect or clean it before running setup.';
    END IF;

    SELECT country_code INTO v_country
    FROM erp.countries
    ORDER BY country_code
    LIMIT 1;

    IF NOT FOUND THEN
        -- Dedicated temporary country in this isolated development fixture.
        INSERT INTO erp.countries (country_code, country_name)
        VALUES ('XHF', v_tag)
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
    END IF;

    INSERT INTO erp.categories (category_name)
    VALUES (v_tag) RETURNING category_id INTO v_category;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag, v_category, 10.00, 100) RETURNING product_id INTO v_product;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag, v_country) RETURNING supplier_id INTO v_supplier;

    INSERT INTO erp.product_suppliers (product_id, supplier_id)
    VALUES (v_product, v_supplier);

    INSERT INTO erp.customers (customer_name, phone, country_code)
    VALUES (v_tag, '00000000000', v_country) RETURNING customer_id INTO v_customer;

    INSERT INTO erp.shippers (shipper_name, country_code)
    VALUES (v_tag, v_country) RETURNING shipper_id INTO v_shipper;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (v_customer, v_ceo, CURRENT_DATE, 5.00,
            v_tag, 'Test address', v_country, 'Test city')
    RETURNING order_id INTO v_order;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order, v_product, 10.00, 1),
           (v_order, v_product, 10.00, 2);

    INSERT INTO erp.order_shippers (order_id, shipper_id)
    VALUES (v_order, v_shipper);
END;
$$;

COMMIT;

-- Confirm exactly two lines were committed.
SELECT o.order_id, od.order_detail_id, od.quantity
FROM erp.orders AS o
JOIN erp.order_details AS od ON od.order_id = o.order_id
WHERE o.delivery_recipient = '__HF42_CONCURRENCY__'
ORDER BY od.order_detail_id;

-- ============================================================
-- 2A. SESSION A (execute in first Query Tool; do not commit yet)
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

DELETE FROM erp.order_details
WHERE order_detail_id = (
    SELECT MIN(od.order_detail_id)
    FROM erp.order_details AS od
    JOIN erp.orders AS o ON o.order_id = od.order_id
    WHERE o.delivery_recipient = '__HF42_CONCURRENCY__'
)
RETURNING order_detail_id;

-- ============================================================
-- 2B. SESSION B (execute in second, independent Query Tool)
-- Keep session A's transaction open while running this block.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

DELETE FROM erp.order_details
WHERE order_detail_id = (
    SELECT MAX(od.order_detail_id)
    FROM erp.order_details AS od
    JOIN erp.orders AS o ON o.order_id = od.order_id
    WHERE o.delivery_recipient = '__HF42_CONCURRENCY__'
)
RETURNING order_detail_id;

-- ============================================================
-- 3. COMMIT (run separately in each session: A, then B)
-- At least one transaction must fail; expect SQLSTATE 40001
-- for a serialization conflict. A failure may occur before COMMIT.
-- If an error leaves a session aborted, run ROLLBACK there.
-- ============================================================

COMMIT;

-- ============================================================
-- 4. VERIFY (run only after both transactions have ended)
-- Expected: one remaining line when one transaction committed.
-- If both were aborted, two lines remain; rerun the concurrency
-- experiment before calling it a successful contention test.
-- Zero remaining lines is an integrity failure.
-- ============================================================

SELECT
    o.order_id,
    COUNT(od.order_detail_id) AS remaining_lines,
    CASE
        WHEN COUNT(od.order_detail_id) = 1 THEN 'PASS: one line remains'
        WHEN COUNT(od.order_detail_id) = 2 THEN 'INCONCLUSIVE: both lines remain'
        ELSE 'FAIL: invalid order state'
    END AS test_result
FROM erp.orders AS o
LEFT JOIN erp.order_details AS od ON od.order_id = o.order_id
WHERE o.delivery_recipient = '__HF42_CONCURRENCY__'
GROUP BY o.order_id;

-- ============================================================
-- 5. CLEANUP (execute once, after recording the results)
-- Remove only the fixture rows. The cleanup is transactional.
-- Do not run if another test or application is using the fixtures.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

DO $$
DECLARE
    v_tag CONSTANT TEXT := '__HF42_CONCURRENCY__';
    v_order INTEGER;
    v_product INTEGER;
    v_supplier INTEGER;
    v_category INTEGER;
    v_customer INTEGER;
    v_shipper INTEGER;
    v_fixture_ceo INTEGER;
    v_fixture_country VARCHAR(3);
BEGIN
    SELECT order_id, customer_id INTO STRICT v_order, v_customer
    FROM erp.orders WHERE delivery_recipient = v_tag;

    SELECT product_id, category_id INTO STRICT v_product, v_category
    FROM erp.products WHERE product_name = v_tag;

    SELECT supplier_id INTO STRICT v_supplier
    FROM erp.suppliers WHERE supplier_name = v_tag;

    SELECT shipper_id INTO STRICT v_shipper
    FROM erp.shippers WHERE shipper_name = v_tag;

    SELECT employee_id INTO v_fixture_ceo
    FROM erp.employees
    WHERE first_name = v_tag AND last_name = 'CEO';

    SELECT country_code INTO v_fixture_country
    FROM erp.countries
    WHERE country_name = v_tag AND country_code = 'XHF';

    -- Order deletion cascades to its lines and carrier assignments.
    DELETE FROM erp.orders WHERE order_id = v_order;

    DELETE FROM erp.product_suppliers
    WHERE product_id = v_product AND supplier_id = v_supplier;

    DELETE FROM erp.products WHERE product_id = v_product;
    DELETE FROM erp.suppliers WHERE supplier_id = v_supplier;
    DELETE FROM erp.categories WHERE category_id = v_category;

    DELETE FROM erp.shippers WHERE shipper_id = v_shipper;
    DELETE FROM erp.customers WHERE customer_id = v_customer;

    -- NULL means setup reused an existing record, so nothing is deleted.
    DELETE FROM erp.employees WHERE employee_id = v_fixture_ceo;
    DELETE FROM erp.countries WHERE country_code = v_fixture_country;

    RAISE NOTICE 'HF42 concurrency fixtures removed.';
END;
$$;

COMMIT;
