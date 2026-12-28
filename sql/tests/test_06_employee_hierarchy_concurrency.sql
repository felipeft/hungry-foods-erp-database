-- HF-43: Concurrent employee hierarchy validation
-- Execute each numbered section separately in the specified session.
-- DO NOT execute the entire file at once.
--
-- Use only a disposable database named hungry_foods_hf43_test.
-- Apply the version-controlled 01, 02, 03, 05 and 06 DDL scripts first.
-- Do not run setup in the main development database.
--
-- Employee records cannot be physically deleted under HF-43.
-- After recording results and finishing any regression tests, close
-- both sessions and drop only the disposable test database in pgAdmin.

-- ============================================================
-- 1. SETUP: execute once in either session
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

DO $$
DECLARE
    v_country VARCHAR(3);
    v_ceo INTEGER;
    v_manager_a INTEGER;
    v_manager_b INTEGER;
    v_tag CONSTANT TEXT := '__HF43_CONCURRENCY__';
BEGIN
    IF current_database() <> 'hungry_foods_hf43_test' THEN
        RAISE EXCEPTION 'Use the disposable database hungry_foods_hf43_test only.';
    END IF;

    IF EXISTS (SELECT 1 FROM erp.employees) THEN
        RAISE EXCEPTION 'The concurrency fixture requires an empty employees table.';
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

    INSERT INTO erp.employees (
        first_name, last_name, job_title, is_ceo, birth_date, hire_date, country_code
    )
    VALUES (
        v_tag, 'CEO', 'CEO', TRUE, DATE '1970-01-01', DATE '2000-01-01', v_country
    )
    RETURNING employee_id INTO v_ceo;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, country_code
    )
    VALUES (
        v_tag, 'Manager A', 'Manager', DATE '1980-01-01', DATE '2010-01-01', v_country
    )
    RETURNING employee_id INTO v_manager_a;

    INSERT INTO erp.employees (
        first_name, last_name, job_title, birth_date, hire_date, country_code
    )
    VALUES (
        v_tag, 'Manager B', 'Manager', DATE '1980-01-01', DATE '2010-01-01', v_country
    )
    RETURNING employee_id INTO v_manager_b;

    INSERT INTO erp.employee_supervisors (employee_id, supervisor_id)
    VALUES (v_manager_a, v_ceo), (v_manager_b, v_ceo);
END;
$$;

COMMIT;

-- Confirm that the initial hierarchy contains exactly two links to the CEO.
SELECT
    e.last_name AS employee,
    s.last_name AS supervisor
FROM erp.employee_supervisors AS es
JOIN erp.employees AS e ON e.employee_id = es.employee_id
JOIN erp.employees AS s ON s.employee_id = es.supervisor_id
WHERE e.first_name = '__HF43_CONCURRENCY__'
ORDER BY e.last_name, s.last_name;

-- ============================================================
-- 2A. SESSION A: Manager A reports additionally to Manager B
-- Do not commit until the second session has attempted its insert.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

INSERT INTO erp.employee_supervisors (employee_id, supervisor_id)
SELECT a.employee_id, b.employee_id
FROM erp.employees AS a
CROSS JOIN erp.employees AS b
WHERE current_database() = 'hungry_foods_hf43_test'
    AND a.first_name = '__HF43_CONCURRENCY__'
    AND a.last_name = 'Manager A'
    AND b.first_name = '__HF43_CONCURRENCY__'
    AND b.last_name = 'Manager B'
RETURNING employee_id, supervisor_id;

-- ============================================================
-- 2B. SESSION B: Manager B reports additionally to Manager A
-- Execute while session A's transaction is still open.
-- ============================================================

BEGIN ISOLATION LEVEL SERIALIZABLE;

INSERT INTO erp.employee_supervisors (employee_id, supervisor_id)
SELECT b.employee_id, a.employee_id
FROM erp.employees AS a
CROSS JOIN erp.employees AS b
WHERE current_database() = 'hungry_foods_hf43_test'
    AND a.first_name = '__HF43_CONCURRENCY__'
    AND a.last_name = 'Manager A'
    AND b.first_name = '__HF43_CONCURRENCY__'
    AND b.last_name = 'Manager B'
RETURNING employee_id, supervisor_id;

-- ============================================================
-- 3. COMMIT: execute separately in both sessions (A, then B)
-- Each insert is valid in isolation, but both would form a cycle.
-- Expect a serialization failure (40001) in one session. It may
-- occur during an insert or at COMMIT. If a session is left
-- aborted, run ROLLBACK there before proceeding.
-- ============================================================

COMMIT;

-- ============================================================
-- 4. VERIFY: execute only after both transactions are finished
-- Expected: three fixture links, one manager-to-manager link,
-- and zero employees who can reach their own employee ID.
-- ============================================================

WITH RECURSIVE fixture AS (
    SELECT employee_id, last_name
    FROM erp.employees
    WHERE first_name = '__HF43_CONCURRENCY__'
),
reporting_paths (employee_id, ancestor_id) AS (
    SELECT employee_id, supervisor_id
    FROM erp.employee_supervisors

    UNION

    SELECT rp.employee_id, es.supervisor_id
    FROM reporting_paths AS rp
    JOIN erp.employee_supervisors AS es
        ON es.employee_id = rp.ancestor_id
),
metrics AS (
    SELECT
        (SELECT COUNT(*) FROM fixture) AS fixture_employees,
        (
            SELECT COUNT(*)
            FROM erp.employee_supervisors AS es
            JOIN fixture AS e ON e.employee_id = es.employee_id
            JOIN fixture AS s ON s.employee_id = es.supervisor_id
        ) AS fixture_links,
        (
            SELECT COUNT(*)
            FROM erp.employee_supervisors AS es
            JOIN fixture AS e ON e.employee_id = es.employee_id
            JOIN fixture AS s ON s.employee_id = es.supervisor_id
            WHERE e.last_name IN ('Manager A', 'Manager B')
                AND s.last_name IN ('Manager A', 'Manager B')
        ) AS manager_to_manager_links,
        (
            SELECT COUNT(DISTINCT employee_id)
            FROM reporting_paths
            WHERE employee_id = ancestor_id
        ) AS cyclic_employees
)
SELECT
    fixture_employees,
    fixture_links,
    manager_to_manager_links,
    cyclic_employees,
    CASE
        WHEN current_database() <> 'hungry_foods_hf43_test'
            THEN 'FAIL: wrong database'
        WHEN fixture_employees <> 3
            THEN 'FAIL: missing or duplicate fixture employees'
        WHEN cyclic_employees > 0
            THEN 'FAIL: reporting cycle exists'
        WHEN fixture_links = 3 AND manager_to_manager_links = 1
            THEN 'PASS: one cross-link remains; no reporting cycle'
        WHEN fixture_links = 2 AND manager_to_manager_links = 0
            THEN 'INCONCLUSIVE: both cross-links were rejected'
        ELSE 'FAIL: unexpected hierarchy state'
    END AS test_result
FROM metrics;

-- Verify all final-state hierarchy rules, including CEO and active endpoints.
SELECT erp.fn_assert_employee_hierarchy();

-- ============================================================
-- 5. CLEANUP
-- No DELETE on employees: lifecycle rules deliberately forbid it.
-- After all tests are complete, close sessions and drop only
-- hungry_foods_hf43_test in pgAdmin. Never drop the main database.
-- ============================================================
