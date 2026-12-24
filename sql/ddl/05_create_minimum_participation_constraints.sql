-- HF-42: Implement minimum participation constraints
-- Dependencies: 01_create_schema.sql, 02_create_tables.sql,
-- and 03_create_constraints.sql must already be applied.
-- All operational writes to the participating tables must use
-- SERIALIZABLE transactions. Retry the whole transaction on SQLSTATE 40001.
-- Constraint triggers validate the final state by default.
-- This script does not implement stock allocation, terminal-order protection,
-- CEO uniqueness/existence, inactive reporting-link restrictions or cycle checks.

BEGIN;

-- Prevent concurrent data changes while installing and validating the triggers.
LOCK TABLE
    erp.categories,
    erp.products,
    erp.suppliers,
    erp.product_suppliers,
    erp.orders,
    erp.order_details,
    erp.order_shippers,
    erp.employees,
    erp.employee_supervisors
IN SHARE ROW EXCLUSIVE MODE;

-- 1. Minimum participation validation functions

-- categories: at least one row in products.
CREATE OR REPLACE FUNCTION erp.fn_assert_category_participation(
    p_category_id INTEGER
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM erp.categories
        WHERE category_id = p_category_id
    )
    AND NOT EXISTS (
        SELECT 1
        FROM erp.products
        WHERE category_id = p_category_id
    ) THEN
        RAISE EXCEPTION
            'Category % must have at least one product.',
            p_category_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

-- products: at least one row in product_suppliers.
CREATE OR REPLACE FUNCTION erp.fn_assert_product_participation(
    p_product_id INTEGER
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM erp.products
        WHERE product_id = p_product_id
    )
    AND NOT EXISTS (
        SELECT 1
        FROM erp.product_suppliers
        WHERE product_id = p_product_id
    ) THEN
        RAISE EXCEPTION
            'Product % must have at least one supplier.',
            p_product_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

-- suppliers: at least one row in product_suppliers.
CREATE OR REPLACE FUNCTION erp.fn_assert_supplier_participation(
    p_supplier_id INTEGER
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM erp.suppliers
        WHERE supplier_id = p_supplier_id
    )
    AND NOT EXISTS (
        SELECT 1
        FROM erp.product_suppliers
        WHERE supplier_id = p_supplier_id
    ) THEN
        RAISE EXCEPTION
            'Supplier % must have at least one product.',
            p_supplier_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

-- orders: at least one order line and one carrier assignment.
-- Skip a deleted order so that its permitted cascading deletion can succeed.
CREATE OR REPLACE FUNCTION erp.fn_assert_order_participation(
    p_order_id INTEGER
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM erp.orders
        WHERE order_id = p_order_id
    ) THEN
        IF NOT EXISTS (
            SELECT 1
            FROM erp.order_details
            WHERE order_id = p_order_id
        ) THEN
            RAISE EXCEPTION
                'Order % must have at least one order line.',
                p_order_id
                USING ERRCODE = '23514';
        END IF;

        IF NOT EXISTS (
            SELECT 1
            FROM erp.order_shippers
            WHERE order_id = p_order_id
        ) THEN
            RAISE EXCEPTION
                'Order % must have at least one shipper.',
                p_order_id
                USING ERRCODE = '23514';
        END IF;
    END IF;
END;
$$;

-- employees: every active non-CEO employee needs an active direct supervisor.
CREATE OR REPLACE FUNCTION erp.fn_assert_employee_participation(
    p_employee_id INTEGER
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM erp.employees
        WHERE employee_id = p_employee_id
            AND termination_date IS NULL
            AND NOT is_ceo
    )
    AND NOT EXISTS (
        SELECT 1
        FROM erp.employee_supervisors AS es
        INNER JOIN erp.employees AS s
            ON s.employee_id = es.supervisor_id
        WHERE es.employee_id = p_employee_id
            AND s.termination_date IS NULL
    ) THEN
        RAISE EXCEPTION
            'Active non-CEO employee % must have at least one active direct supervisor.',
            p_employee_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

-- 2. Deferred trigger functions
-- Parent INSERT/UPDATE: validate NEW.
-- Child DELETE/UPDATE: validate OLD, since its previous parent may lose
-- the last required dependent row. If a parent no longer exists, skip it.

CREATE OR REPLACE FUNCTION erp.fn_validate_category_participation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_TABLE_NAME = 'categories' THEN
        PERFORM erp.fn_assert_category_participation(NEW.category_id);
    ELSE
        PERFORM erp.fn_assert_category_participation(OLD.category_id);
    END IF;

    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION erp.fn_validate_product_participation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_TABLE_NAME = 'products' THEN
        PERFORM erp.fn_assert_product_participation(NEW.product_id);
    ELSE
        PERFORM erp.fn_assert_product_participation(OLD.product_id);
    END IF;

    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION erp.fn_validate_supplier_participation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_TABLE_NAME = 'suppliers' THEN
        PERFORM erp.fn_assert_supplier_participation(NEW.supplier_id);
    ELSE
        PERFORM erp.fn_assert_supplier_participation(OLD.supplier_id);
    END IF;

    RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION erp.fn_validate_order_participation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_TABLE_NAME = 'orders' THEN
        PERFORM erp.fn_assert_order_participation(NEW.order_id);
    ELSE
        PERFORM erp.fn_assert_order_participation(OLD.order_id);
    END IF;

    RETURN NULL;
END;
$$;

-- Employee changes can affect both their own supervision and that of reports.
CREATE OR REPLACE FUNCTION erp.fn_validate_employee_participation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_TABLE_NAME = 'employees' THEN
        IF TG_OP <> 'INSERT' THEN
            PERFORM erp.fn_assert_employee_participation(OLD.employee_id);

            PERFORM erp.fn_assert_employee_participation(es.employee_id)
            FROM erp.employee_supervisors AS es
            WHERE es.supervisor_id = OLD.employee_id;
        END IF;

        IF TG_OP <> 'DELETE' THEN
            PERFORM erp.fn_assert_employee_participation(NEW.employee_id);

            PERFORM erp.fn_assert_employee_participation(es.employee_id)
            FROM erp.employee_supervisors AS es
            WHERE es.supervisor_id = NEW.employee_id;
        END IF;
    ELSE
        -- Deleting or reassigning a link may leave its old employee
        -- without an active supervisor.
        PERFORM erp.fn_assert_employee_participation(OLD.employee_id);
    END IF;

    RETURN NULL;
END;
$$;

-- 3. Transaction isolation guard
-- All writes affecting these invariants must participate in PostgreSQL's
-- serializable conflict detection. TRUNCATE bypasses row triggers, so
-- reject it on the participating tables.

CREATE OR REPLACE FUNCTION erp.fn_guard_minimum_participation_writes()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'TRUNCATE' THEN
        RAISE EXCEPTION
            'TRUNCATE is not allowed on %.% because it bypasses minimum participation row triggers.',
            TG_TABLE_SCHEMA, TG_TABLE_NAME
            USING ERRCODE = '0A000';
    END IF;

    IF current_setting('transaction_isolation') <> 'serializable' THEN
        RAISE EXCEPTION
            'Writes to %.% require SERIALIZABLE transaction isolation.',
            TG_TABLE_SCHEMA, TG_TABLE_NAME
            USING ERRCODE = '25000',
                  HINT = 'Start the transaction with BEGIN ISOLATION LEVEL SERIALIZABLE.';
    END IF;

    RETURN NULL;
END;
$$;

-- 4. Validate data already present before enabling enforcement.
-- Creating a constraint trigger does not automatically validate old rows.
-- An empty schema passes this check.

DO $$
BEGIN
    PERFORM erp.fn_assert_category_participation(category_id)
    FROM erp.categories;

    PERFORM erp.fn_assert_product_participation(product_id)
    FROM erp.products;

    PERFORM erp.fn_assert_supplier_participation(supplier_id)
    FROM erp.suppliers;

    PERFORM erp.fn_assert_order_participation(order_id)
    FROM erp.orders;

    PERFORM erp.fn_assert_employee_participation(employee_id)
    FROM erp.employees;
END;
$$;

-- 5. Deferred constraint triggers
-- Drop only the named triggers owned by this script before recreating them.
-- This allows replacement of the initially installed category trigger.

-- categories minimum participation

DROP TRIGGER IF EXISTS ct_categories_minimum_products
    ON erp.categories;

CREATE CONSTRAINT TRIGGER ct_categories_minimum_products
AFTER INSERT OR UPDATE ON erp.categories
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_category_participation();

DROP TRIGGER IF EXISTS ct_products_category_participation
    ON erp.products;

CREATE CONSTRAINT TRIGGER ct_products_category_participation
AFTER DELETE OR UPDATE ON erp.products
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_category_participation();

-- products minimum participation

DROP TRIGGER IF EXISTS ct_products_minimum_suppliers
    ON erp.products;

CREATE CONSTRAINT TRIGGER ct_products_minimum_suppliers
AFTER INSERT OR UPDATE ON erp.products
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_product_participation();

DROP TRIGGER IF EXISTS ct_product_suppliers_product_participation
    ON erp.product_suppliers;

CREATE CONSTRAINT TRIGGER ct_product_suppliers_product_participation
AFTER DELETE OR UPDATE ON erp.product_suppliers
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_product_participation();

-- suppliers minimum participation

DROP TRIGGER IF EXISTS ct_suppliers_minimum_products
    ON erp.suppliers;

CREATE CONSTRAINT TRIGGER ct_suppliers_minimum_products
AFTER INSERT OR UPDATE ON erp.suppliers
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_supplier_participation();

DROP TRIGGER IF EXISTS ct_product_suppliers_supplier_participation
    ON erp.product_suppliers;

CREATE CONSTRAINT TRIGGER ct_product_suppliers_supplier_participation
AFTER DELETE OR UPDATE ON erp.product_suppliers
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_supplier_participation();

-- orders minimum participation

DROP TRIGGER IF EXISTS ct_orders_minimum_participation
    ON erp.orders;

CREATE CONSTRAINT TRIGGER ct_orders_minimum_participation
AFTER INSERT OR UPDATE ON erp.orders
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_order_participation();

DROP TRIGGER IF EXISTS ct_order_details_order_participation
    ON erp.order_details;

CREATE CONSTRAINT TRIGGER ct_order_details_order_participation
AFTER DELETE OR UPDATE ON erp.order_details
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_order_participation();

DROP TRIGGER IF EXISTS ct_order_shippers_order_participation
    ON erp.order_shippers;

CREATE CONSTRAINT TRIGGER ct_order_shippers_order_participation
AFTER DELETE OR UPDATE ON erp.order_shippers
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_order_participation();

-- employees minimum participation

DROP TRIGGER IF EXISTS ct_employees_minimum_supervision
    ON erp.employees;

CREATE CONSTRAINT TRIGGER ct_employees_minimum_supervision
AFTER INSERT OR UPDATE OR DELETE ON erp.employees
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_employee_participation();

DROP TRIGGER IF EXISTS ct_employee_supervisors_minimum_supervision
    ON erp.employee_supervisors;

CREATE CONSTRAINT TRIGGER ct_employee_supervisors_minimum_supervision
AFTER DELETE OR UPDATE ON erp.employee_supervisors
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_employee_participation();

-- 6. Statement-level isolation and TRUNCATE guards

DROP TRIGGER IF EXISTS trg_categories_participation_write_guard
    ON erp.categories;

CREATE TRIGGER trg_categories_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.categories
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_products_participation_write_guard
    ON erp.products;

CREATE TRIGGER trg_products_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.products
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_suppliers_participation_write_guard
    ON erp.suppliers;

CREATE TRIGGER trg_suppliers_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.suppliers
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_product_suppliers_participation_write_guard
    ON erp.product_suppliers;

CREATE TRIGGER trg_product_suppliers_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.product_suppliers
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_orders_participation_write_guard
    ON erp.orders;

CREATE TRIGGER trg_orders_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.orders
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_order_details_participation_write_guard
    ON erp.order_details;

CREATE TRIGGER trg_order_details_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.order_details
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_order_shippers_participation_write_guard
    ON erp.order_shippers;

CREATE TRIGGER trg_order_shippers_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.order_shippers
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_employees_participation_write_guard
    ON erp.employees;

CREATE TRIGGER trg_employees_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.employees
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

DROP TRIGGER IF EXISTS trg_employee_supervisors_participation_write_guard
    ON erp.employee_supervisors;

CREATE TRIGGER trg_employee_supervisors_participation_write_guard
BEFORE INSERT OR UPDATE OR DELETE OR TRUNCATE ON erp.employee_supervisors
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_guard_minimum_participation_writes();

COMMIT;
