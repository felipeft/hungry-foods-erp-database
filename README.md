# Hungry Foods: ERP Database

A relational PostgreSQL database for a fictional food distribution company. The project models the transactional operations of an ERP, including customer management, employee hierarchy, product sourcing, inventory allocation, sales orders and shipping.

**Status:** Database implementation validated (HF-46). Sample data and analytical workloads are the next stages.  
**Database:** PostgreSQL, schema `erp`  
**Workload:** OLTP

## Overview

I started this project after completing a database design course. Rather than starting with SQL scripts, I reverse-engineered an existing ERP model, identified structural limitations and documented the business requirements before creating the database.

The project follows the database development life cycle, from requirements engineering and data modeling to SQL implementation, transactional integrity, deployment validation and, eventually, query optimization and business analysis.

The database has been reproduced from scratch using the version-controlled SQL scripts. Its installation and functional validation can be run through two entry points, `deploy.sql` and `validate.sql`.

## Business scope

| Domain | Responsibilities |
| --- | --- |
| Customers | Customer registration, contact information and geographic references |
| Employees | Employment lifecycle, reporting hierarchy and order responsibility |
| Products | Product categories, catalog prices, available inventory and discontinued status |
| Suppliers | Supplier registration and product sourcing relationships |
| Sales | Order acceptance, product lines, transaction prices, discounts and cancellation |
| Shipping | Carrier assignments, freight, dispatch and delivery addresses |
| Reference data | Country codes and product categories |

The project focuses on the transactional database layer. An application interface, REST API, payment processing, tax calculation, ETL pipelines and a data warehouse are outside the current scope.

## Data modeling

The conceptual, logical and physical models were developed in Draw.io using Crow's Foot notation.

### Conceptual data model

The conceptual model identifies the nine business entities and their 13 relationships, without committing to PostgreSQL data types or implementation details.

![Conceptual data model](docs/diagrams/conceptual-data-model.drawio.png)

### Logical data model

The logical model resolves many-to-many relationships through associative entities and defines the attributes, keys and functional dependencies. Each relation was reviewed against 1NF, 2NF and 3NF.

The normalization review removed the independent employee-status flag. Employment status is derived from the effective termination date. The implementation review later introduced explicit CEO identification and order cancellation dates without changing the relationship structure.

![Logical data model](docs/diagrams/logical-data-model.drawio.png)

[Normalization review](docs/normalization-review.md)

### Physical data model

The physical model translates the normalized design into PostgreSQL data types, identity columns, constraints, referential actions and an initial indexing strategy.

![Physical data model](docs/diagrams/physical-data-model.drawio.png)

[Physical design specification](docs/physical-design.md)

### Database inventory

The following counts were verified against the PostgreSQL system catalogs during HF-46.

| Object | Count |
| --- | ---: |
| Tables | 12 |
| Columns | 70 |
| Mandatory / nullable columns | 49 / 21 |
| Primary keys | 12 |
| Composite primary keys | 3 |
| Foreign keys | 16 |
| Alternate keys | 2 |
| Identity columns | 8 |
| Explicit defaults | 4 |
| Check constraints | 14 |
| B-tree indexes | 23 |
| PostgreSQL functions | 26 |
| Application triggers (excluding internal triggers) | 32 |
| Deferred application constraint triggers | 13 |

Of the 23 indexes, 12 support primary keys, two enforce normalized country and category name uniqueness, one enforces CEO role uniqueness, and eight support priority foreign-key lookups.

### Table inventory

| Classification | Tables |
| --- | --- |
| Reference data | `countries`, `categories` |
| Master data | `customers`, `employees`, `shippers`, `suppliers`, `products` |
| Transactional data | `orders`, `order_details` |
| Associative entities | `employee_supervisors`, `product_suppliers`, `order_shippers` |

## Database implementation

### Declarative integrity

- Named primary keys, foreign keys, check constraints and identity columns.
- Surrogate identifiers generated with `GENERATED ALWAYS AS IDENTITY`.
- Exact-decimal monetary values in BRL using `NUMERIC(12,2)` and percentage discounts using `NUMERIC(5,2)`.
- Explicit referential actions: all 16 foreign keys use `ON UPDATE RESTRICT`; 14 use `ON DELETE RESTRICT` and two use `ON DELETE CASCADE` for order components, subject to lifecycle validation.
- Composite primary keys prevent duplicate supplier, carrier and supervision associations. Repeated product lines within an order are allowed.

### Minimum participation

Deferred constraint triggers validate required relationships at transaction completion. This allows a category, its first product and the required supplier association to be created in one atomic operation.

Orders must have at least one line and one carrier. Products and suppliers must be linked, and every active non-CEO employee must have at least one active direct supervisor. Operational writes to the participating tables require `SERIALIZABLE` transactions; callers must retry the entire transaction after a serialization failure when appropriate.

### Employee hierarchy and lifecycle

- A partial unique index permits at most one CEO; final-state validation requires exactly one when an active workforce exists.
- The CEO cannot have a supervisor. Other active employees may have multiple direct supervisors.
- Self-supervision, circular reporting relationships and links involving former employees are rejected.
- Employment dates are validated against the business calendar in the `America/Fortaleza` time zone, including the minimum hiring age of 16.
- Former employee records and historical order assignments are preserved. New order assignments require an active employee.

### Order lifecycle and inventory

- Orders begin in a pending state. Dispatch and cancellation are mutually exclusive and terminal.
- Inventory is deducted at order acceptance. Pending-order quantity changes apply the net allocation difference; dispatch does not deduct stock a second time.
- Cancellation restores allocated stock exactly once, while preserving the order and its historical lines.
- A controlled administrative operation allows eligible pending orders to be deleted, with stock restoration and cascade of their components.
- Dispatched and cancelled orders are protected against modification and deletion.
- Statement-level stock adjustments, row locking and serializable transactions protect concurrent allocations and prevent overselling in the tested scenarios.
- Transaction prices and delivery addresses are stored independently of current catalog prices and customer addresses.

### Indexing

The eight priority foreign-key indexes support common joins, order-line retrieval and reverse associations. The leading columns of composite primary keys are not indexed again without a demonstrated need.

Country and category names use unique expression indexes over trimmed, lowercase text. HF-45 testing exposed a locale-dependent failure when comparing accented uppercase and lowercase characters, so the expressions explicitly use the deterministic ICU collation `pg_catalog."und-x-icu"`. The tested case and surrounding-space variants are rejected as duplicates, while accent distinctions remain significant.

The remaining five geographic foreign-key candidates and other conditional business-query indexes will be evaluated with representative data and execution plans. No performance gain is claimed based solely on index creation.

## Installation and validation

### Prerequisites

- A running PostgreSQL server and the `psql` command-line client.
- A database encoded in UTF-8 with the deterministic ICU collation `pg_catalog."und-x-icu"` available.
- A PostgreSQL role that owns the ERP objects or has the privileges required for installation and testing.
- An empty target database with no existing `erp` schema.

The examples below use a local server at `localhost:5432` and the development role `postgres`. Adjust the host, port and role for your environment. Do not commit database credentials.

On macOS, if `psql` is not on the PATH, use the PostgreSQL installation's binary directory or install the Homebrew `libpq` client tools and add their binary directory to the PATH. Confirm availability with `psql --version`.

### 1. Clone the repository

```bash
git clone https://github.com/felipeft/hungry-foods-erp-database.git
cd hungry-foods-erp-database
```

### 2. Create a disposable test database

Create the database in pgAdmin or run the following command from the terminal (the role must have database creation privileges):

```bash
psql -X -h localhost -p 5432 -U postgres -d postgres \
  -c 'CREATE DATABASE hungry_foods_hf46_test;'
```

The validation scripts are intended for this disposable database, not for a populated ERP database. Do not remove or reuse the main development database to run these tests.

### 3. Deploy the schema

```bash
psql -X -h localhost -p 5432 -U postgres \
  -d hungry_foods_hf46_test -f sql/deploy.sql
```

The deployment entry point verifies the target prerequisites and runs seven DDL scripts in order.

| Step | Script | Responsibility |
| ---: | --- | --- |
| 01 | `01_create_schema.sql` | Create the `erp` schema |
| 02 | `02_create_tables.sql` | Create the 12 tables and local constraints |
| 03 | `03_create_constraints.sql` | Create foreign keys and referential actions |
| 04 | `04_create_indexes.sql` | Create the initial unique expression and priority FK indexes |
| 05 | `05_create_minimum_participation_constraints.sql` | Implement deferred participation and transaction guards |
| 06 | `06_create_employee_hierarchy_and_lifecycle_rules.sql` | Implement employee hierarchy, lifecycle and CEO index |
| 07 | `07_create_order_lifecycle_and_inventory_rules.sql` | Implement order lifecycle, inventory and controlled operations |

Expected output:

```text
Hungry Foods database deployment completed successfully.
```

The entry points use psql-specific commands. Run them through `psql` or pgAdmin's PSQL Tool, not the SQL Query Tool. They stop on unexpected errors. The deployment is a fresh-install process rather than an idempotent migration runner; earlier steps can remain committed if a later step fails. Diagnose the failure and use a new disposable database for another clean-install attempt.

### 4. Validate the installation

```bash
psql -X -h localhost -p 5432 -U postgres \
  -d hungry_foods_hf46_test -f sql/validate.sql
```

This entry point performs a structural audit, runs the functional suites, and repeats the structural and empty-table checks after the tests. It requires the disposable database name used above.

Expected output:

```text
Hungry Foods database validation completed successfully.
```

All functional fixtures are rolled back. Identity sequences may advance even when the records are rolled back.

### 5. Reinstallation protection

Running `deploy.sql` again against the installed test database is deliberately rejected before the DDL scripts begin:

```text
ERROR: Schema erp already exists. A fresh database is required.
```

The noninteractive psql process returns exit code `3` on this expected failure. The deployment script does not drop an existing schema or migrate an existing installation.

## Testing and validation results

HF-46 verified a clean installation starting with an empty database and running only the version-controlled scripts.

| Test suite | Result |
| --- | ---: |
| HF-46: Initial structural validation | 21/21 |
| HF-45: Index uniqueness | 14/14 |
| HF-42: Minimum participation | 34/34 |
| HF-43: Employee hierarchy and lifecycle | 37/37 |
| HF-44: Order lifecycle and inventory | 72/72 |
| HF-46: Post-test structural validation | 21/21 |
| Total across the reported suite runs | 199/199 |

The additional HF-42 isolation guard (G01) also passed. The initial and final structural audits confirmed the expected catalog inventory, including both ICU indexes and all 32 enabled application triggers. All 12 expected tables remained empty following rollback of the functional fixtures.

The deployment guard was tested separately and correctly rejected a second installation attempt, with exit code 3.

Concurrency tests were executed separately during the implementation tasks:

- HF-42: concurrent removal of order lines preserved minimum participation.
- HF-43: competing hierarchy updates did not introduce a reporting cycle.
- HF-44: competing stock allocations prevented overselling; concurrent cancellation restored stock exactly once.

The concurrency scripts are separate from the single-session `validate.sql` runner and require their own setup and concurrent sessions.

The validated scope is schema installation and the tested business rules. Production operational roles, complete raw-input validation before type conversion, representative sample data, query performance benchmarks and analytical workloads are not established by these test results.

## Tools and development workflow

| Tool | Use |
| --- | --- |
| PostgreSQL | Relational database, transactions and integrity constraints |
| SQL / PL/pgSQL | DDL, functions, triggers and validation tests |
| psql | Scripted deployment and test execution |
| pgAdmin 4 | Database inspection and interactive SQL development |
| Draw.io | Conceptual, logical and physical data models |
| Jira | Kanban board and task tracking |
| Git / GitHub | Version control, task branches and pull requests |

The project is managed in Jira using the workflow To Do, In Progress, In Review and Done. Changes are organized by task, developed on dedicated branches and reviewed through pull requests.

## Roadmap

| Phase | Status |
| --- | --- |
| Project setup, conventions and task planning | Completed |
| Reverse engineering and source ERP analysis | Completed |
| Requirements and business rules | Completed |
| Conceptual, logical and physical modeling | Completed |
| Normalization review and data dictionary | Completed |
| PostgreSQL schema and declarative integrity | Implemented |
| Business-rule and transactional enforcement | Implemented and tested |
| Initial database indexes | Implemented and tested |
| Clean deployment and installation validation (HF-46) | Validated |
| Synthetic sample data generation and loading | Next stage |
| Business queries and views | Planned |
| Query performance analysis and index tuning | Planned |
| Final project documentation and review | Planned |

## Repository structure

```text
hungry-foods-erp-database/
├── docs/
│   ├── diagrams/
│   │   ├── conceptual-data-model.drawio
│   │   ├── conceptual-data-model.drawio.png
│   │   ├── logical-data-model.drawio
│   │   ├── logical-data-model.drawio.png
│   │   ├── physical-data-model.drawio
│   │   └── physical-data-model.drawio.png
│   ├── conventions.md
│   ├── source-model-analysis.md
│   ├── requirements.md
│   ├── business-rules.md
│   ├── data-dictionary.md
│   ├── normalization-review.md
│   ├── physical-design.md
│   └── implementation-decisions.md
├── sql/
│   ├── deploy.sql
│   ├── validate.sql
│   ├── ddl/
│   │   ├── 01_create_schema.sql
│   │   ├── 02_create_tables.sql
│   │   ├── 03_create_constraints.sql
│   │   ├── 04_create_indexes.sql
│   │   ├── 05_create_minimum_participation_constraints.sql
│   │   ├── 06_create_employee_hierarchy_and_lifecycle_rules.sql
│   │   └── 07_create_order_lifecycle_and_inventory_rules.sql
│   └── tests/
│       ├── test_04_initial_indexes.sql
│       ├── test_05_minimum_participation_constraints.sql
│       ├── test_05_minimum_participation_concurrency.sql
│       ├── test_06_employee_hierarchy_and_lifecycle_rules.sql
│       ├── test_06_employee_hierarchy_concurrency.sql
│       ├── test_07_order_lifecycle_and_inventory_rules.sql
│       ├── test_07_order_lifecycle_and_inventory_concurrency.sql
│       └── test_08_database_installation.sql
└── README.md
```

## Documentation

| Document | Contents |
| --- | --- |
| [Project conventions](docs/conventions.md) | Naming, SQL standards, repository workflow and Definition of Done |
| [Source ERP model analysis](docs/source-model-analysis.md) | Original model, limitations and proposed improvements |
| [Project requirements](docs/requirements.md) | Functional and non-functional requirements and project scope |
| [Business rules](docs/business-rules.md) | Approved business behavior and validation scenarios |
| [Data dictionary](docs/data-dictionary.md) | Attribute definitions, logical domains, types and key properties |
| [Normalization review](docs/normalization-review.md) | Functional dependencies, normal forms and normalization decisions |
| [Physical design](docs/physical-design.md) | PostgreSQL specifications, constraints, referential actions and indexing strategy |
| [Implementation decisions](docs/implementation-decisions.md) | Design decisions, lifecycle semantics, transaction boundaries and enforcement policies |

## Future work

The completed transactional database will support the next portfolio stages: generating a consistent synthetic workload, developing business queries and views, and evaluating query performance using representative execution plans.

In a separate data engineering project, Hungry Foods may also serve as the OLTP source for an ETL or ELT pipeline, dimensional modeling and business intelligence.
