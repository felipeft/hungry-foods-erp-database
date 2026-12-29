-- HF-46: Complete functional validation
-- Execute using psql against the disposable test database.

\set ON_ERROR_STOP on

\echo 'Starting Hungry Foods database validation...'

\echo 'Step 1: Installation and structural validation'
\ir tests/test_08_database_installation.sql

\echo 'Step 2: Initial indexes functional tests'
\ir tests/test_04_initial_indexes.sql

\echo 'Step 3: Minimum participation tests'
\ir tests/test_05_minimum_participation_constraints.sql

\echo 'Step 4: Employee hierarchy and lifecycle tests'
\ir tests/test_06_employee_hierarchy_and_lifecycle_rules.sql

\echo 'Step 5: Order lifecycle and inventory tests'
\ir tests/test_07_order_lifecycle_and_inventory_rules.sql

\echo 'Step 6: Post-test structural and empty-table validation'
\ir tests/test_08_database_installation.sql

\echo 'Hungry Foods database validation completed successfully.'