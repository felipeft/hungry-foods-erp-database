-- HF-43: Implement employee hierarchy and lifecycle rules
-- Dependencies: 01_create_schema.sql, 02_create_tables.sql,
-- 03_create_constraints.sql and 05_create_minimum_participation_constraints.sql.
-- Business rules: BR-010, BR-011, BR-012, BR-054, BR-062, BR-067, BR-068.
-- Use SERIALIZABLE for operational writes, as required by HF-42.
-- The current reporting graph is validated at transaction completion.
-- Employment dates use the business calendar in America/Fortaleza.

BEGIN;

-- Prevent concurrent writes while installing and auditing the rules.
LOCK TABLE
    erp.employees,
    erp.employee_supervisors,
    erp.orders
IN SHARE ROW EXCLUSIVE MODE;

-- 1. CEO uniqueness
-- At most one row may have is_ceo = TRUE.
-- During succession, clear the former CEO flag before setting the next one.

CREATE UNIQUE INDEX IF NOT EXISTS uq_employees_single_ceo
    ON erp.employees (is_ceo)
    WHERE is_ceo IS TRUE;

-- 2. Business date and employment date validation
-- Use statement time in an explicit business time zone, not session time zone.
-- The existing table CHECKs still enforce date ordering and minimum hire age.

CREATE OR REPLACE FUNCTION erp.fn_business_date()
RETURNS DATE
LANGUAGE SQL
STABLE
AS $$
    SELECT (statement_timestamp() AT TIME ZONE 'America/Fortaleza')::DATE;
$$;

CREATE OR REPLACE FUNCTION erp.fn_assert_employee_effective_dates(
    p_birth_date DATE,
    p_hire_date DATE,
    p_termination_date DATE
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_business_date DATE := erp.fn_business_date();
BEGIN
    IF p_birth_date > v_business_date THEN
        RAISE EXCEPTION 'Birth date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    IF p_hire_date > v_business_date THEN
        RAISE EXCEPTION 'Hire date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;

    IF p_termination_date IS NOT NULL
        AND p_termination_date > v_business_date
    THEN
        RAISE EXCEPTION 'Termination date cannot be in the future.'
            USING ERRCODE = '23514';
    END IF;
END;
$$;

-- 3. Employee record lifecycle
-- Employment ends by recording an effective termination date.
-- Retain employee IDs and records for historical orders.
-- Rehiring and multiple employment periods are outside the current scope.

CREATE OR REPLACE FUNCTION erp.fn_guard_employee_lifecycle()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Employee % cannot be deleted. Record an effective termination instead.',
            OLD.employee_id
            USING ERRCODE = '23514';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.employee_id IS DISTINCT FROM OLD.employee_id THEN
            RAISE EXCEPTION 'Employee identifier % cannot be changed.',
                OLD.employee_id
                USING ERRCODE = '23514';
        END IF;

        IF OLD.termination_date IS NOT NULL
            AND NEW.termination_date IS NULL
        THEN
            RAISE EXCEPTION 'Former employee % cannot be reactivated.',
                OLD.employee_id
                USING ERRCODE = '23514';
        END IF;
    END IF;

    PERFORM erp.fn_assert_employee_effective_dates(
        NEW.birth_date,
        NEW.hire_date,
        NEW.termination_date
    );

    RETURN NEW;
END;
$$;

-- 4. Final-state hierarchy validation
-- HF-42 enforces the minimum of one active direct supervisor for each
-- active non-CEO employee. Validate the remaining graph rules here.

CREATE OR REPLACE FUNCTION erp.fn_assert_employee_hierarchy()
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_active_count BIGINT;
    v_ceo_count BIGINT;
    v_employee_id INTEGER;
    v_supervisor_id INTEGER;
BEGIN
    -- Exactly one CEO if active employees exist; none otherwise.
    SELECT
        COUNT(*) FILTER (WHERE termination_date IS NULL),
        COUNT(*) FILTER (WHERE is_ceo)
    INTO v_active_count, v_ceo_count
    FROM erp.employees;

    IF v_active_count > 0 AND v_ceo_count <> 1 THEN
        RAISE EXCEPTION 'An active workforce must have exactly one CEO.'
            USING ERRCODE = '23514';
    END IF;

    IF v_active_count = 0 AND v_ceo_count <> 0 THEN
        RAISE EXCEPTION 'No CEO is allowed when no employee is active.'
            USING ERRCODE = '23514';
    END IF;

    -- The CEO may supervise others, but cannot report to another employee.
    SELECT es.employee_id, es.supervisor_id
    INTO v_employee_id, v_supervisor_id
    FROM erp.employee_supervisors AS es
    JOIN erp.employees AS e
        ON e.employee_id = es.employee_id
    WHERE e.is_ceo
    ORDER BY es.employee_id, es.supervisor_id
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'CEO % cannot have a supervisor (found %).',
            v_employee_id, v_supervisor_id
            USING ERRCODE = '23514';
    END IF;

    -- Both ends of every current reporting link must be active.
    SELECT es.employee_id, es.supervisor_id
    INTO v_employee_id, v_supervisor_id
    FROM erp.employee_supervisors AS es
    JOIN erp.employees AS e
        ON e.employee_id = es.employee_id
    JOIN erp.employees AS s
        ON s.employee_id = es.supervisor_id
    WHERE e.termination_date IS NOT NULL
        OR s.termination_date IS NOT NULL
    ORDER BY es.employee_id, es.supervisor_id
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION
            'Reporting relationship (% -> %) must connect two active employees.',
            v_employee_id, v_supervisor_id
            USING ERRCODE = '23514';
    END IF;

    -- Compute transitive reachability.
    -- UNION eliminates repeated (employee_id, ancestor_id) pairs, so this
    -- recursion terminates even if the reporting graph contains a cycle.
    -- A person who can reach their own ID has an invalid reporting path.

    WITH RECURSIVE reporting_paths (employee_id, ancestor_id) AS (
        SELECT
            employee_id,
            supervisor_id
        FROM erp.employee_supervisors

        UNION

        SELECT
            rp.employee_id,
            es.supervisor_id
        FROM reporting_paths AS rp
        JOIN erp.employee_supervisors AS es
            ON es.employee_id = rp.ancestor_id
    )
    SELECT employee_id INTO v_employee_id
    FROM reporting_paths
    WHERE employee_id = ancestor_id
    ORDER BY employee_id
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'Circular reporting relationship detected for employee %.',
            v_employee_id
            USING ERRCODE = '23514';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION erp.fn_validate_employee_hierarchy()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM erp.fn_assert_employee_hierarchy();
    RETURN NULL;
END;
$$;

-- 5. Order assignment eligibility
-- Validate new assignments at the write boundary.
-- Existing order references remain valid after an employee leaves.
-- An unchanged employee_id does not constitute a new assignment.
-- Nonexistent employee IDs are handled by the existing foreign key.

CREATE OR REPLACE FUNCTION erp.fn_guard_order_employee_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF NEW.employee_id IS NOT DISTINCT FROM OLD.employee_id THEN
            RETURN NEW;
        END IF;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM erp.employees
        WHERE employee_id = NEW.employee_id
            AND termination_date IS NOT NULL
    ) THEN
        RAISE EXCEPTION
            'New order assignments require an active employee (employee % is inactive).',
            NEW.employee_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

-- 6. Audit existing records before enabling the new rules
-- Do not reject historical orders referencing former employees.
-- The database may be empty. No existing data is modified.

DO $$
BEGIN
    PERFORM erp.fn_assert_employee_effective_dates(
        birth_date,
        hire_date,
        termination_date
    )
    FROM erp.employees;

    PERFORM erp.fn_assert_employee_participation(employee_id)
    FROM erp.employees;

    PERFORM erp.fn_assert_employee_hierarchy();
END;
$$;

-- 7. Immediate row-level lifecycle and assignment triggers

DROP TRIGGER IF EXISTS trg_employees_lifecycle_guard
    ON erp.employees;

CREATE TRIGGER trg_employees_lifecycle_guard
BEFORE INSERT OR UPDATE OR DELETE ON erp.employees
FOR EACH ROW
EXECUTE FUNCTION erp.fn_guard_employee_lifecycle();

DROP TRIGGER IF EXISTS trg_orders_employee_assignment_guard
    ON erp.orders;

CREATE TRIGGER trg_orders_employee_assignment_guard
BEFORE INSERT OR UPDATE ON erp.orders
FOR EACH ROW
EXECUTE FUNCTION erp.fn_guard_order_employee_assignment();

-- 8. Deferred hierarchy triggers
-- Both tables can affect the final reporting graph.
-- Keep the existing HF-42 participation constraints and isolation guards.

DROP TRIGGER IF EXISTS ct_employees_validate_hierarchy
    ON erp.employees;

CREATE CONSTRAINT TRIGGER ct_employees_validate_hierarchy
AFTER INSERT OR UPDATE ON erp.employees
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_employee_hierarchy();

DROP TRIGGER IF EXISTS ct_employee_supervisors_validate_hierarchy
    ON erp.employee_supervisors;

CREATE CONSTRAINT TRIGGER ct_employee_supervisors_validate_hierarchy
AFTER INSERT OR UPDATE OR DELETE ON erp.employee_supervisors
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW
EXECUTE FUNCTION erp.fn_validate_employee_hierarchy();

COMMIT;
