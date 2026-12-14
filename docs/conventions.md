# Project Conventions

## 1. Purpose

This document defines the technical and development standards for the Hungry Foods ERP Database project. Its goal is to ensure consistency, readability, data integrity, reproducibility, and maintainability throughout the project lifecycle.

The project uses PostgreSQL as its relational database management system, pgAdmin 4 as its local administration tool, Git and GitHub for version control, Jira for task management, and Draw.io for database modeling.

## 2. General Standards

- Use English for database identifiers, source files, documentation, Jira tickets, branches, commits, and pull requests.
- Use descriptive and consistent names. Avoid unnecessary abbreviations, reserved SQL keywords, spaces, and special characters in database identifiers.
- Prefer simple, maintainable solutions over unnecessary architectural complexity.
- Document significant design decisions and deviations from the original ERP model.
- Never commit credentials, connection secrets, or real personal data.

## 3. Database Naming Conventions

| Object | Convention | Example |
| --- | --- | --- |
| Database | `snake_case`, lowercase | `hungry_foods` |
| Schema | `snake_case`, lowercase | `erp` |
| Table | Plural, `snake_case` | `customers` |
| Column | `snake_case`, singular when appropriate | `customer_name` |
| Primary key | `<entity>_id` for single-column surrogate keys | `customer_id` |
| Foreign key | Same name as the referenced key when possible | `customer_id` |
| Boolean column | Descriptive predicate | `is_active` |
| Date column | Descriptive name | `order_date` |
| Timestamp column | Descriptive name, commonly ending in `_at` | `created_at` |
| View | Descriptive `snake_case`, prefixed with `vw_` | `vw_monthly_sales` |
| Primary key constraint | `pk_<table>` | `pk_customers` |
| Foreign key constraint | `fk_<table>_<referenced_table>` | `fk_orders_customers` |
| Unique constraint | `uq_<table>_<column_or_purpose>` | `uq_categories_name` |
| Check constraint | `chk_<table>_<column_or_rule>` | `chk_products_unit_price` |
| Index | `idx_<table>_<column_or_purpose>` | `idx_orders_customer_id` |

Use the foreign key's role in its name when multiple relationships reference the same table, such as `fk_employees_manager`. Keep identifiers within PostgreSQL's standard 63-byte identifier limit.

The initial database architecture uses a single application schema named `erp`. Database objects should be schema-qualified in project SQL scripts, for example `erp.customers`.

## 4. Data Modeling Standards

- Use the original ERP diagram as the starting point, not as an unquestionable specification.
- Identify entities, attributes, relationships, cardinalities, and optionality before implementing tables.
- Review the relational model against First, Second, and Third Normal Forms (1NF, 2NF, and 3NF).
- Define primary keys, foreign keys, data types, nullability, defaults, and business constraints during the modeling phase.
- Use natural, surrogate, or composite keys according to entity semantics and documented requirements.
- Keep historical transaction data when required by business rules, even when this introduces intentional redundancy.
- Maintain the editable Draw.io diagram and its exported PNG in `docs/diagrams/`.
- Document column definitions and business rules in the data dictionary and business rules documents.

## 5. PostgreSQL Data Type Guidelines

| Data category | Preferred approach |
| --- | --- |
| Generated numeric identifiers | `INTEGER` or `BIGINT` with identity columns, according to expected volume |
| Text | `TEXT`, or `VARCHAR(n)` when a meaningful length restriction exists |
| Monetary values | `NUMERIC(p, s)` with precision and scale defined by business requirements |
| Quantities and counts | Appropriate integer type for whole units; `NUMERIC` for fractional quantities when required |
| Calendar dates | `DATE` |
| Events representing an instant in time | `TIMESTAMPTZ` |
| Logical flags | `BOOLEAN` |
| Phone numbers and postal codes | Text types, preserving leading zeros and formatting |

Select types according to the semantics of the data. Avoid floating-point types for exact monetary calculations. Final column types, precision, and scale must be determined during database modeling.

## 6. Data Integrity Standards

- Every table must have a primary key.
- Define foreign keys for relationships that require referential integrity.
- Use `NOT NULL` for mandatory attributes, `UNIQUE` for business-defined uniqueness, and `CHECK` for valid ranges and conditions.
- Define default values only when they represent a valid business assumption.
- Choose `ON DELETE` and `ON UPDATE` behavior explicitly according to each relationship; do not apply cascading deletes indiscriminately.
- Name constraints explicitly using the agreed naming conventions, including primary, foreign, unique, and check constraints.
- Test valid and invalid operations. A successful table creation alone does not prove that business rules are enforced.

## 7. SQL Coding Standards

- Write SQL keywords in uppercase and identifiers in lowercase `snake_case`.
- Use four spaces for indentation and avoid tabs.
- Place major query clauses on separate lines and format complex expressions consistently.
- End SQL statements with a semicolon.
- Use explicit `JOIN` syntax and meaningful table aliases.
- Specify column names in `INSERT` statements and avoid `SELECT *` in reusable analytical queries and views.
- Use comments to explain non-obvious business rules or technical decisions, rather than restating the SQL syntax.
- Save SQL files with UTF-8 encoding and a final newline.
- Use transactions where atomic execution is required. Make destructive operations explicit and never include unexpected data deletion in routine setup scripts.

## 8. Indexing and Performance

- Create indexes based on query patterns, join conditions, and measured performance needs.
- Review frequently used foreign key columns as potential indexing candidates; PostgreSQL does not automatically index referencing foreign key columns.
- Do not duplicate indexes already provided by primary key or unique constraints.
- Use `EXPLAIN` and `EXPLAIN ANALYZE` to evaluate execution plans where appropriate.
- Compare relevant execution plans before and after optimization using a representative dataset.
- Avoid unnecessary indexes and document the reason for each significant performance-related change.

## 9. Repository Structure

The following structure is the planned target. Files and directories should be introduced as their corresponding tasks are completed, rather than created as empty placeholders.

```text
hungry-foods/
├── docs/
│   ├── conventions.md
│   ├── requirements.md
│   ├── business-rules.md
│   ├── data-dictionary.md
│   ├── diagrams/
│   │   ├── hungry-foods.drawio
│   │   └── hungry-foods.png
│   └── decisions/
├── sql/
│   ├── ddl/
│   │   ├── 01_create_schema.sql
│   │   ├── 02_create_tables.sql
│   │   ├── 03_create_constraints.sql
│   │   └── 04_create_indexes.sql
│   ├── dml/
│   │   ├── 01_insert_reference_data.sql
│   │   ├── 02_insert_master_data.sql
│   │   └── 03_insert_transactional_data.sql
│   ├── queries/
│   └── views/
├── tests/
├── .gitignore
├── README.md
└── LICENSE
```

- `docs/`: technical documentation, diagrams, and significant design decisions.
- `sql/ddl/`: database structure and constraints (Data Definition Language).
- `sql/dml/`: sample data population (Data Manipulation Language).
- `sql/queries/`: business-oriented analytical queries.
- `sql/views/`: reusable database views.
- `tests/`: integrity, business rule, and data quality validation scripts.

Execute numbered scripts in dependency order within each directory. Define mandatory local constraints when creating tables if appropriate, and use the separate constraints script for remaining relationships or constraints without duplicating definitions. Insert parent records before dependent records. Document the complete execution order in the README as the implementation evolves.

Use synthetic or appropriately licensed sample data. The database must be reproducible from the version-controlled scripts in a fresh development environment. The database itself is not a substitute for version-controlled SQL files.

## 10. Git and GitHub Standards

### 10.1. Branches

The `main` branch represents the reviewed, stable state of the project. Create a short-lived branch from the up-to-date `main` branch for each task that changes the repository.

Branch format:

```text
<type>/<JIRA-ID>-<short-description>
```

Examples (illustrative Jira IDs):

```text
feature/HF-18-create-schema
docs/HF-11-define-project-conventions
fix/HF-32-fix-foreign-key
test/HF-24-validate-integrity
```

Use lowercase, hyphen-separated descriptions and preserve the Jira ticket identifier.

### 10.2. Commits

Use Conventional Commits with the Jira ticket identifier as the scope:

```text
<type>(<JIRA-ID>): <short-description>
```

| Type | Purpose |
| --- | --- |
| `feat` | New database structure or functionality |
| `fix` | Bug fixes |
| `docs` | Documentation changes |
| `chore` | Project maintenance and configuration |
| `test` | Test creation or modification |
| `refactor` | Internal changes without changing intended behavior |
| `perf` | Performance improvements |

Examples:

```text
docs(HF-11): define project conventions
feat(HF-18): create ERP database schema
test(HF-24): validate referential integrity
```

Keep commits focused on related changes. Use concise imperative descriptions in English. Avoid committing unrelated files or secrets.

### 10.3. Pull Requests

- Open a pull request before merging task-related changes into `main`.
- Include the Jira ticket identifier in the pull request title.
- Describe the changes, validation performed, and any relevant design decisions.
- Review the diff and verify the ticket's acceptance criteria before merging.
- Delete the temporary branch after the merge when it is no longer needed.

## 11. Jira Workflow

| Status | Meaning |
| --- | --- |
| To Do | Planned and ready to be started |
| In Progress | Work is actively being performed |
| In Review | Implementation is ready for validation or review |
| Done | Acceptance criteria have been met and relevant changes have been merged |

Use Epics for major project phases, Tasks for technical deliverables, Subtasks when additional decomposition is useful, and Bugs for identified defects.

Each Task should include an objective, acceptance criteria, and an expected deliverable. Keep one implementation task actively in progress whenever practical. Link the relevant pull request in the Jira ticket; setup tasks that do not change repository files do not require a pull request.

## 12. Definition of Done

A task is considered complete when all applicable conditions below are satisfied:

- [ ] The acceptance criteria have been met.
- [ ] The implementation follows the project conventions.
- [ ] Relevant SQL changes have been executed and validated in PostgreSQL.
- [ ] Applicable positive and negative test cases have been checked.
- [ ] Relevant documentation and diagrams have been updated.
- [ ] Repository changes have been committed, reviewed, and merged into `main`.
- [ ] The pull request has been linked to the corresponding Jira ticket, when applicable.
- [ ] The Jira ticket has been moved to `Done`.

## 13. Changes to Conventions

These conventions are a living document. Changes should be justified, reviewed, and version-controlled. Significant changes to the data model or architecture should be recorded in `docs/decisions/` when appropriate.
