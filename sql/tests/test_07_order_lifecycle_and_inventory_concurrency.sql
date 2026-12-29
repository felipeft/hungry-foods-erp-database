-- HF-44: Concurrent inventory and lifecycle tests
-- Use only a disposable database named hungry_foods_hf44_test.
-- Install the version-controlled 01, 02, 03, 05, 06 and 07 DDL scripts.
-- Execute each numbered section separately; NEVER execute the whole file.
-- Use two independent Query Tools (different pg_backend_pid values).
-- Session B may wait on a row lock. While it waits, commit session A.
-- A serialization failure (40001) is expected for the conflicting write.
-- If a transaction is aborted, ROLLBACK before running further commands.
-- Employee history cannot be physically deleted; drop only the disposable
-- test database after recording all results and closing its connections.

-- ============================================================
-- 1. SETUP (execute once in either session)
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

DO $$
DECLARE
    v_tag CONSTANT TEXT := '__HF44_CONCURRENCY__';
    v_country VARCHAR(3);
    v_ceo INTEGER;
    v_category INTEGER;
    v_supplier INTEGER;
    v_competition_product INTEGER;
    v_base_product INTEGER;
    v_cancel_product INTEGER;
    v_customer INTEGER;
    v_shipper INTEGER;
    v_order_a INTEGER;
    v_order_b INTEGER;
    v_cancel_order INTEGER;
BEGIN
    IF current_database() <> 'hungry_foods_hf44_test' THEN
        RAISE EXCEPTION 'Use the disposable database hungry_foods_hf44_test only.';
    END IF;

    IF EXISTS (SELECT 1 FROM erp.employees)
        OR EXISTS (SELECT 1 FROM erp.orders)
        OR EXISTS (SELECT 1 FROM erp.products)
    THEN
        RAISE EXCEPTION 'HF44 concurrency setup requires an empty disposable fixture database.';
    END IF;

    SELECT country_code INTO v_country
    FROM erp.countries ORDER BY country_code LIMIT 1;

    IF NOT FOUND THEN
        INSERT INTO erp.countries (country_code, country_name)
        VALUES ('BRA', 'Brazil')
        RETURNING country_code INTO v_country;
    END IF;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, is_ceo, birth_date, hire_date, country_code
    )
    VALUES (v_tag, 'CEO', 'CEO', TRUE, DATE '1970-01-01', DATE '2000-01-01', v_country)
    RETURNING employee_id INTO v_ceo;

    INSERT INTO erp.categories (category_name)
    VALUES (v_tag) RETURNING category_id INTO v_category;

    INSERT INTO erp.suppliers (supplier_name, country_code)
    VALUES (v_tag, v_country) RETURNING supplier_id INTO v_supplier;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' COMPETITION', v_category, 10.00, 10)
    RETURNING product_id INTO v_competition_product;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' BASE', v_category, 5.00, 100)
    RETURNING product_id INTO v_base_product;

    INSERT INTO erp.products (product_name, category_id, unit_price, units_in_stock)
    VALUES (v_tag || ' CANCELLATION', v_category, 20.00, 20)
    RETURNING product_id INTO v_cancel_product;

    INSERT INTO erp.product_suppliers (product_id, supplier_id)
    VALUES (v_competition_product, v_supplier),
           (v_base_product, v_supplier),
           (v_cancel_product, v_supplier);

    INSERT INTO erp.customers (customer_name, phone, country_code)
    VALUES (v_tag, '00000000000', v_country) RETURNING customer_id INTO v_customer;

    INSERT INTO erp.shippers (shipper_name, country_code)
    VALUES (v_tag, v_country) RETURNING shipper_id INTO v_shipper;

    -- Both competing orders begin valid, with a separate base product.
    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_ceo, erp.fn_business_date(), 0,
        v_tag || ' ORDER A', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_order_a;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_ceo, erp.fn_business_date(), 0,
        v_tag || ' ORDER B', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_order_b;

    INSERT INTO erp.orders (
        customer_id, employee_id, order_date, freight_cost,
        delivery_recipient, delivery_address, delivery_country_code, delivery_city
    )
    VALUES (
        v_customer, v_ceo, erp.fn_business_date(), 0,
        v_tag || ' CANCEL ORDER', 'Test address', v_country, 'Test city'
    )
    RETURNING order_id INTO v_cancel_order;

    INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
    VALUES (v_order_a, v_base_product, 5.00, 1),
           (v_order_b, v_base_product, 5.00, 1),
           (v_cancel_order, v_cancel_product, 20.00, 5);

    INSERT INTO erp.order_shippers (order_id, shipper_id)
    VALUES (v_order_a, v_shipper), (v_order_b, v_shipper), (v_cancel_order, v_shipper);
END;
$$;

COMMIT;

-- Expected: BASE=98, CANCELLATION=15, COMPETITION=10.
SELECT product_name, units_in_stock
FROM erp.products
WHERE product_name LIKE '__HF44_CONCURRENCY__%'
ORDER BY product_name;

-- ============================================================
-- 2A. COMPETING ALLOCATION: SESSION A
-- Allocate 6 units from 10 available. Do not commit yet.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
SELECT o.order_id, p.product_id, 10.00, 6
FROM erp.orders AS o
CROSS JOIN erp.products AS p
WHERE current_database() = 'hungry_foods_hf44_test'
    AND o.delivery_recipient = '__HF44_CONCURRENCY__ ORDER A'
    AND p.product_name = '__HF44_CONCURRENCY__ COMPETITION'
RETURNING order_detail_id, order_id, quantity;

-- ============================================================
-- 2B. COMPETING ALLOCATION: SESSION B
-- Run while A is open. B may wait for the shared product row.
-- Do NOT wait for B to finish before committing A.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

INSERT INTO erp.order_details (order_id, product_id, unit_price, quantity)
SELECT o.order_id, p.product_id, 10.00, 6
FROM erp.orders AS o
CROSS JOIN erp.products AS p
WHERE current_database() = 'hungry_foods_hf44_test'
    AND o.delivery_recipient = '__HF44_CONCURRENCY__ ORDER B'
    AND p.product_name = '__HF44_CONCURRENCY__ COMPETITION'
RETURNING order_detail_id, order_id, quantity;

-- ============================================================
-- 2C. COMMIT: execute A first while B is waiting, then B if its
-- insert returned successfully. If B errored, run ROLLBACK in B.
-- Expect one successful allocation and one rejected allocation.
-- ============================================================

COMMIT;

-- ============================================================
-- 2D. VERIFY: both sessions must have ended their transactions.
-- Expected: available=4, allocated=6, allocation_lines=1.
-- ============================================================

WITH metrics AS (
    SELECT
        p.product_id,
        p.units_in_stock AS available,
        COALESCE(SUM(d.quantity), 0) AS allocated,
        COUNT(d.order_detail_id) AS allocation_lines
    FROM erp.products AS p
    LEFT JOIN erp.order_details AS d ON d.product_id = p.product_id
    WHERE p.product_name = '__HF44_CONCURRENCY__ COMPETITION'
    GROUP BY p.product_id, p.units_in_stock
)
SELECT *,
    CASE
        WHEN current_database() <> 'hungry_foods_hf44_test'
            THEN 'FAIL: wrong database'
        WHEN available = 4 AND allocated = 6 AND allocation_lines = 1
            THEN 'PASS: one allocation accepted; no overselling'
        WHEN available = 10 AND allocated = 0 AND allocation_lines = 0
            THEN 'INCONCLUSIVE: both allocations rejected'
        ELSE 'FAIL: unexpected allocation or stock balance'
    END AS test_result
FROM metrics;

-- ============================================================
-- 3A. CONCURRENT CANCELLATION: SESSION A
-- Cancel the same pending order containing 5 allocated units.
-- Do not commit yet; cancellation will restore stock from 15 to 20.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

UPDATE erp.orders
SET cancel_date = erp.fn_business_date()
WHERE current_database() = 'hungry_foods_hf44_test'
    AND delivery_recipient = '__HF44_CONCURRENCY__ CANCEL ORDER'
RETURNING order_id, ship_date, cancel_date;

-- ============================================================
-- 3B. CONCURRENT CANCELLATION: SESSION B
-- Run while A is open. B may wait for the same order row.
-- Commit A while B is waiting.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

UPDATE erp.orders
SET cancel_date = erp.fn_business_date()
WHERE current_database() = 'hungry_foods_hf44_test'
    AND delivery_recipient = '__HF44_CONCURRENCY__ CANCEL ORDER'
RETURNING order_id, ship_date, cancel_date;

-- ============================================================
-- 3C. COMMIT: A first, then B if its update succeeded.
-- If B errored, ROLLBACK B. A second cancellation must not
-- succeed. A terminal-state rejection (23514) is also valid if
-- B begins its actual write after A has already committed.
-- ============================================================

COMMIT;

-- ============================================================
-- 3D. VERIFY: both sessions must have ended their transactions.
-- Expected: available=20, historical_quantity=5, line_count=1,
-- carrier_count=1, no dispatch date and one cancellation date.
-- ============================================================

WITH metrics AS (
    SELECT
        o.order_id,
        o.ship_date,
        o.cancel_date,
        p.units_in_stock AS available,
        (
            SELECT COALESCE(SUM(d.quantity), 0)
            FROM erp.order_details AS d
            WHERE d.order_id = o.order_id AND d.product_id = p.product_id
        ) AS historical_quantity,
        (
            SELECT COUNT(*) FROM erp.order_details AS d
            WHERE d.order_id = o.order_id
        ) AS line_count,
        (
            SELECT COUNT(*) FROM erp.order_shippers AS s
            WHERE s.order_id = o.order_id
        ) AS carrier_count
    FROM erp.orders AS o
    CROSS JOIN erp.products AS p
    WHERE o.delivery_recipient = '__HF44_CONCURRENCY__ CANCEL ORDER'
        AND p.product_name = '__HF44_CONCURRENCY__ CANCELLATION'
)
SELECT *,
    CASE
        WHEN current_database() <> 'hungry_foods_hf44_test'
            THEN 'FAIL: wrong database'
        WHEN ship_date IS NULL AND cancel_date IS NOT NULL
            AND available = 20 AND historical_quantity = 5
            AND line_count = 1 AND carrier_count = 1
            THEN 'PASS: stock restored exactly once; history preserved'
        WHEN ship_date IS NULL AND cancel_date IS NULL AND available = 15
            THEN 'INCONCLUSIVE: both cancellations rejected'
        ELSE 'FAIL: unexpected cancellation or stock balance'
    END AS test_result
FROM metrics;

-- ============================================================
-- 4. CLEANUP
-- After recording the result and finishing regression tests, close all
-- connections and drop only hungry_foods_hf44_test using pgAdmin.
-- Do not attempt to delete employees or terminal orders to reset fixtures.
-- ============================================================
