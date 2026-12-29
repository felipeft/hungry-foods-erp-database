-- HF-44: Implement order lifecycle and inventory management rules
-- Dependencies: 01, 02, 03, 05 and 06 DDL scripts.
-- Business rules: BR-024, BR-032, BR-034-036, BR-056-058, BR-067, BR-069-070.
--
-- Install as the ERP table owner in a development database with no orders.
-- Existing order allocations from before HF-44 cannot be inferred safely.
-- All operational writes require SERIALIZABLE (HF-42).
-- Retry the entire transaction on 40001 or 40P01.
-- Stock deltas are applied once per statement and product.
-- For a multi-statement edit, release decreases before allocating increases.

BEGIN;

LOCK TABLE
    erp.products,
    erp.orders,
    erp.order_details,
    erp.order_shippers
IN SHARE ROW EXCLUSIVE MODE;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class
        WHERE oid IN ('erp.products'::REGCLASS, 'erp.orders'::REGCLASS)
            AND pg_catalog.pg_get_userbyid(relowner) <> current_user
    ) THEN
        RAISE EXCEPTION
            'Install HF44 as the owner of the products and orders tables.';
    END IF;

    IF EXISTS (SELECT 1 FROM erp.orders) THEN
        RAISE EXCEPTION
            'HF44 requires an empty orders table at installation. Reconcile existing inventory before migration.';
    END IF;
END;
$$;

-- 1. Single inventory adjustment path
-- A positive delta restores/adds available stock.
-- A negative delta allocates/removes available stock.
-- NO KEY UPDATE is compatible with the KEY SHARE locks used by foreign keys.

CREATE OR REPLACE FUNCTION erp.fn_apply_stock_delta(
    p_product_id INTEGER,
    p_delta NUMERIC
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_available INTEGER;
    v_new_available NUMERIC;
BEGIN
    IF current_setting('transaction_isolation') <> 'serializable' THEN
        RAISE EXCEPTION 'Inventory adjustments require SERIALIZABLE transaction isolation.'
            USING ERRCODE = '25000';
    END IF;

    IF p_delta IS NULL
        OR p_delta::TEXT IN ('NaN', 'Infinity', '-Infinity')
        OR p_delta <> trunc(p_delta)
    THEN
        RAISE EXCEPTION 'Stock adjustment must be a finite whole number.'
            USING ERRCODE = '23514';
    END IF;

    SELECT units_in_stock INTO v_available
    FROM erp.products
    WHERE product_id = p_product_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product % does not exist.', p_product_id
            USING ERRCODE = '23503';
    END IF;

    v_new_available := v_available::NUMERIC + p_delta;

    IF v_new_available < 0 THEN
        RAISE EXCEPTION
            'Insufficient stock for product %: available %, requested %.',
            p_product_id, v_available, -p_delta
            USING ERRCODE = '23514';
    END IF;

    IF v_new_available > 2147483647 THEN
        RAISE EXCEPTION 'Available stock exceeds INTEGER capacity for product %.',
            p_product_id
            USING ERRCODE = '22003';
    END IF;

    IF p_delta <> 0 THEN
        UPDATE erp.products
        SET units_in_stock = v_new_available::INTEGER
        WHERE product_id = p_product_id;
    END IF;

    RETURN v_new_available::INTEGER;
END;
$$;

-- A controlled administrative entry point for replenishment/correction.
-- The reason is required for explicit intent, not persisted as a stock ledger.
-- The owner may grant EXECUTE to a designated inventory role later.

CREATE OR REPLACE FUNCTION erp.fn_adjust_available_stock(
    p_product_id INTEGER,
    p_delta NUMERIC,
    p_reason TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF p_reason IS NULL OR btrim(p_reason) = '' THEN
        RAISE EXCEPTION 'A stock adjustment reason is required.'
            USING ERRCODE = '23514';
    END IF;

    IF p_delta IS NULL OR p_delta = 0 THEN
        RAISE EXCEPTION 'Stock adjustment must be nonzero.'
            USING ERRCODE = '23514';
    END IF;

    RETURN erp.fn_apply_stock_delta(p_product_id, p_delta);
END;
$$;

-- Restrict nonzero opening balances and manual stock changes to the table
-- owner. Internal SECURITY DEFINER inventory functions run as that owner.
-- Ordinary roles may be granted non-stock catalog operations later.
-- The database owner is trusted and may administer inventory directly.

CREATE OR REPLACE FUNCTION erp.fn_guard_product_stock_write()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_stock_changed BOOLEAN;
    v_owner NAME;
BEGIN
    IF TG_OP = 'INSERT' THEN
        v_stock_changed := NEW.units_in_stock IS DISTINCT FROM 0;
    ELSE
        v_stock_changed := NEW.units_in_stock IS DISTINCT FROM OLD.units_in_stock;
    END IF;

    IF v_stock_changed THEN
        SELECT pg_get_userbyid(relowner) INTO v_owner
        FROM pg_class
        WHERE oid = TG_RELID;

        IF current_user <> v_owner THEN
            RAISE EXCEPTION
                'Direct stock changes are restricted. Use an authorized inventory operation.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- 2. Order header lifecycle
-- All orders must start pending.
-- A dispatched or cancelled order is immutable.
-- A pending physical deletion is an administrative operation.
-- Existing local CHECKs enforce finite dates, ordering and mutual exclusion.

CREATE OR REPLACE FUNCTION erp.fn_guard_order_lifecycle()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_business_date DATE := erp.fn_business_date();
    v_owner NAME;
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.ship_date IS NOT NULL OR OLD.cancel_date IS NOT NULL THEN
            RAISE EXCEPTION 'Terminal order % cannot be deleted.', OLD.order_id
                USING ERRCODE = '23514';
        END IF;

        SELECT pg_get_userbyid(relowner) INTO v_owner
        FROM pg_class
        WHERE oid = TG_RELID;

        IF current_user <> v_owner THEN
            RAISE EXCEPTION 'Pending order deletion requires administrative authorization.'
                USING ERRCODE = '42501';
        END IF;

        RETURN OLD;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NEW.ship_date IS NOT NULL OR NEW.cancel_date IS NOT NULL THEN
            RAISE EXCEPTION 'New orders must start in the pending state.'
                USING ERRCODE = '23514';
        END IF;
    ELSE
        IF OLD.ship_date IS NOT NULL OR OLD.cancel_date IS NOT NULL THEN
            RAISE EXCEPTION 'Terminal order % cannot be modified.', OLD.order_id
                USING ERRCODE = '23514';
        END IF;

        IF NEW.order_id IS DISTINCT FROM OLD.order_id THEN
            RAISE EXCEPTION 'Order identifier % cannot be changed.', OLD.order_id
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF NEW.order_date > v_business_date THEN
        RAISE EXCEPTION 'Order date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.ship_date IS NOT NULL AND NEW.ship_date > v_business_date THEN
        RAISE EXCEPTION 'Dispatch date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.cancel_date IS NOT NULL AND NEW.cancel_date > v_business_date THEN
        RAISE EXCEPTION 'Cancellation date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

-- 3. Lock and validate affected orders before modifying their children
-- A missing parent is permitted only for DELETE, since the authorized
-- ON DELETE CASCADE runs after the parent has been deleted.
-- The FK still protects all ordinary child INSERT/UPDATE operations.

CREATE OR REPLACE FUNCTION erp.fn_lock_pending_order(
    p_order_id INTEGER,
    p_allow_missing BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_ship_date DATE;
    v_cancel_date DATE;
BEGIN
    SELECT ship_date, cancel_date
    INTO v_ship_date, v_cancel_date
    FROM erp.orders
    WHERE order_id = p_order_id
    FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        IF p_allow_missing THEN
            RETURN;
        END IF;

        RAISE EXCEPTION 'Order % does not exist.', p_order_id
            USING ERRCODE = '23503';
    END IF;

    IF v_ship_date IS NOT NULL OR v_cancel_date IS NOT NULL THEN
        RAISE EXCEPTION 'Children of terminal order % cannot be modified.', p_order_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION erp.fn_guard_order_child_lifecycle()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        PERFORM erp.fn_lock_pending_order(NEW.order_id, FALSE);
        RETURN NEW;
    END IF;

    IF TG_OP = 'DELETE' THEN
        PERFORM erp.fn_lock_pending_order(OLD.order_id, TRUE);
        RETURN OLD;
    END IF;

    IF TG_TABLE_NAME = 'order_details' THEN
        IF NEW.order_detail_id IS DISTINCT FROM OLD.order_detail_id THEN
            RAISE EXCEPTION 'Order line identifier % cannot be changed.', OLD.order_detail_id
                USING ERRCODE = '23514';
        END IF;
    END IF;

    -- For a reassignment, both orders must be pending.
    -- Lock the smaller order ID first for a two-parent update.
    IF NEW.order_id = OLD.order_id THEN
        PERFORM erp.fn_lock_pending_order(OLD.order_id, FALSE);
    ELSIF NEW.order_id < OLD.order_id THEN
        PERFORM erp.fn_lock_pending_order(NEW.order_id, FALSE);
        PERFORM erp.fn_lock_pending_order(OLD.order_id, FALSE);
    ELSE
        PERFORM erp.fn_lock_pending_order(OLD.order_id, FALSE);
        PERFORM erp.fn_lock_pending_order(NEW.order_id, FALSE);
    END IF;

    RETURN NEW;
END;
$$;

-- 4. Compute inventory delta from affected order lines
-- Transition tables contain all old/new rows affected by the statement.
-- Multiple lines for the same product are aggregated before stock changes.
-- UPDATE applies old allocations minus new allocations, including product
-- changes. Price/discount-only updates produce zero stock delta.
-- DELETE restores the deleted allocation, including an authorized cascade.
-- Header deletion does NOT separately restore stock.

CREATE OR REPLACE FUNCTION erp.fn_apply_order_line_inventory()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_change RECORD;
BEGIN
    IF TG_OP = 'INSERT' THEN
        FOR v_change IN
            SELECT product_id, -SUM(quantity::NUMERIC) AS stock_delta
            FROM new_lines
            GROUP BY product_id
            ORDER BY product_id
        LOOP
            PERFORM erp.fn_apply_stock_delta(v_change.product_id, v_change.stock_delta);
        END LOOP;

    ELSIF TG_OP = 'UPDATE' THEN
        FOR v_change IN
            SELECT product_id, SUM(delta) AS stock_delta
            FROM (
                SELECT product_id, quantity::NUMERIC AS delta
                FROM old_lines

                UNION ALL

                SELECT product_id, -quantity::NUMERIC AS delta
                FROM new_lines
            ) AS changes
            GROUP BY product_id
            HAVING SUM(delta) <> 0
            ORDER BY product_id
        LOOP
            PERFORM erp.fn_apply_stock_delta(v_change.product_id, v_change.stock_delta);
        END LOOP;

    ELSE
        FOR v_change IN
            SELECT product_id, SUM(quantity::NUMERIC) AS stock_delta
            FROM old_lines
            GROUP BY product_id
            ORDER BY product_id
        LOOP
            PERFORM erp.fn_apply_stock_delta(v_change.product_id, v_change.stock_delta);
        END LOOP;
    END IF;

    RETURN NULL;
END;
$$;

-- 5. Cancellation restores stock exactly once
-- The lifecycle guard prevents any later transition or deletion of the
-- terminal order. Its lines and carrier assignments remain unchanged.
-- Dispatch is intentionally absent from this inventory calculation.

CREATE OR REPLACE FUNCTION erp.fn_restore_cancelled_order_inventory()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_change RECORD;
BEGIN
    FOR v_change IN
        SELECT d.product_id, SUM(d.quantity::NUMERIC) AS stock_delta
        FROM old_orders AS o
        JOIN new_orders AS n
            ON n.order_id = o.order_id
        JOIN erp.order_details AS d
            ON d.order_id = n.order_id
        WHERE o.ship_date IS NULL
            AND o.cancel_date IS NULL
            AND n.cancel_date IS NOT NULL
        GROUP BY d.product_id
        ORDER BY d.product_id
    LOOP
        PERFORM erp.fn_apply_stock_delta(v_change.product_id, v_change.stock_delta);
    END LOOP;

    RETURN NULL;
END;
$$;

-- 6. Controlled administrative deletion
-- Only the owner (or an explicitly authorized role granted EXECUTE later)
-- may call this function. The reason is required but not persisted.
-- The header guard validates pending state, and existing FKs cascade.
-- The line DELETE inventory trigger performs the only stock restoration.

CREATE OR REPLACE FUNCTION erp.fn_delete_erroneous_pending_order(
    p_order_id INTEGER,
    p_reason TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_deleted_id INTEGER;
BEGIN
    IF p_reason IS NULL OR btrim(p_reason) = '' THEN
        RAISE EXCEPTION 'An administrative deletion reason is required.'
            USING ERRCODE = '23514';
    END IF;

    DELETE FROM erp.orders
    WHERE order_id = p_order_id
    RETURNING order_id INTO v_deleted_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order % does not exist.', p_order_id
            USING ERRCODE = '23503';
    END IF;

    RETURN v_deleted_id;
END;
$$;

-- 7. Install the triggers
-- Existing HF42 minimum participation / isolation guards and HF43
-- employee assignment guard remain installed.

DROP TRIGGER IF EXISTS trg_products_stock_write_guard ON erp.products;

CREATE TRIGGER trg_products_stock_write_guard
BEFORE INSERT OR UPDATE ON erp.products
FOR EACH ROW
EXECUTE FUNCTION erp.fn_guard_product_stock_write();

DROP TRIGGER IF EXISTS trg_orders_lifecycle_guard ON erp.orders;

CREATE TRIGGER trg_orders_lifecycle_guard
BEFORE INSERT OR UPDATE OR DELETE ON erp.orders
FOR EACH ROW
EXECUTE FUNCTION erp.fn_guard_order_lifecycle();

DROP TRIGGER IF EXISTS trg_order_details_lifecycle_guard ON erp.order_details;

CREATE TRIGGER trg_order_details_lifecycle_guard
BEFORE INSERT OR UPDATE OR DELETE ON erp.order_details
FOR EACH ROW
EXECUTE FUNCTION erp.fn_guard_order_child_lifecycle();

DROP TRIGGER IF EXISTS trg_order_shippers_lifecycle_guard ON erp.order_shippers;

CREATE TRIGGER trg_order_shippers_lifecycle_guard
BEFORE INSERT OR UPDATE OR DELETE ON erp.order_shippers
FOR EACH ROW
EXECUTE FUNCTION erp.fn_guard_order_child_lifecycle();

DROP TRIGGER IF EXISTS trg_order_details_stock_insert ON erp.order_details;

CREATE TRIGGER trg_order_details_stock_insert
AFTER INSERT ON erp.order_details
REFERENCING NEW TABLE AS new_lines
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_apply_order_line_inventory();

DROP TRIGGER IF EXISTS trg_order_details_stock_update ON erp.order_details;

CREATE TRIGGER trg_order_details_stock_update
AFTER UPDATE ON erp.order_details
REFERENCING OLD TABLE AS old_lines NEW TABLE AS new_lines
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_apply_order_line_inventory();

DROP TRIGGER IF EXISTS trg_order_details_stock_delete ON erp.order_details;

CREATE TRIGGER trg_order_details_stock_delete
AFTER DELETE ON erp.order_details
REFERENCING OLD TABLE AS old_lines
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_apply_order_line_inventory();

DROP TRIGGER IF EXISTS trg_orders_restore_cancelled_stock ON erp.orders;

CREATE TRIGGER trg_orders_restore_cancelled_stock
AFTER UPDATE ON erp.orders
REFERENCING OLD TABLE AS old_orders NEW TABLE AS new_orders
FOR EACH STATEMENT
EXECUTE FUNCTION erp.fn_restore_cancelled_order_inventory();

-- 8. Restrict privileged functions to their owner by default.
-- PostgreSQL checks trigger function EXECUTE permission at trigger creation.
-- Operational roles and explicit grants will be configured separately.
-- The owner must not be used as an ordinary application account.

REVOKE ALL ON FUNCTION erp.fn_apply_stock_delta(INTEGER, NUMERIC) FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_adjust_available_stock(INTEGER, NUMERIC, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_guard_product_stock_write() FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_guard_order_lifecycle() FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_lock_pending_order(INTEGER, BOOLEAN) FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_guard_order_child_lifecycle() FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_apply_order_line_inventory() FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_restore_cancelled_order_inventory() FROM PUBLIC;
REVOKE ALL ON FUNCTION erp.fn_delete_erroneous_pending_order(INTEGER, TEXT) FROM PUBLIC;

REVOKE DELETE ON TABLE erp.orders FROM PUBLIC;
REVOKE UPDATE (units_in_stock) ON TABLE erp.products FROM PUBLIC;

COMMIT;
