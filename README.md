# Hungry Foods: ERP Database

A PostgreSQL database project for a fictional food distribution company. It models the transactional data used by an ERP: customer records, employees, products, suppliers, inventory, sales orders and shipping.

**Status:** Database implementation (HF-35 decision review)  
**Workload:** OLTP  
**Database:** PostgreSQL, application schema `erp`

## Overview

The project began with an existing ERP diagram. Instead of copying its structure directly, I analyzed the original model, identified its limitations and documented the business requirements. The resulting design supports multiple suppliers per product, multiple carriers per order and multiple supervisors per employee.

The objective is to practice the full database development life cycle, from requirements engineering and data modeling to SQL implementation, integrity testing and performance analysis.

## Scope

| Domain | Responsibilities |
| --- | --- |
| Customer management | Registration, contact information and geographic references. |
| Employee management | Employment records, reporting relationships and order responsibility. |
| Product management | Categories, current prices, stock and discontinued products. |
| Supplier management | Supplier records and product sourcing relationships. |
| Sales | Order acceptance, lines, transaction prices, discounts, cancellation and stock allocation. |
| Shipping | Carrier assignments, freight, full-order dispatch and delivery destination. |
| Reference data | Country codes and product categories. |

The project focuses on the database layer. An application interface, REST API, payments, tax calculation, ETL pipelines and a data warehouse are outside the current scope.

## Data model

| Model | Purpose | Status |
| --- | --- | --- |
| Conceptual | Business entities, relationships and cardinalities. | Completed |
| Logical | Attributes, keys, associative entities and normalization. | Completed |
| Physical | PostgreSQL types, defaults, identity columns, constraints, referential actions and indexing candidates. | Completed (HF-33); refined in HF-35 |

### Conceptual data model

The conceptual model contains nine business entities and 13 relationships.

![Conceptual Data Model](docs/diagrams/conceptual-data-model.drawio.png)

### Logical data model

The normalized logical model contains 12 tables and 70 attributes. HF-32 reviewed every relation against 1NF, 2NF and 3NF and removed the independent employee-status flag (NR-001). Active employment is derived from the absence of an effective termination date. HF-35 added explicit CEO identification and order cancellation dates without changing the relationship structure.

![Logical Data Model](docs/diagrams/logical-data-model.drawio.png)

[Normalization review](docs/normalization-review.md)

### Physical data model

The physical model preserves the normalized structure and defines its PostgreSQL-specific representation.

![Physical Data Model](docs/diagrams/physical-data-model.drawio.png)

| Specification | Count |
| --- | ---: |
| Tables | 12 |
| Columns | 70 |
| Mandatory columns | 49 |
| Nullable columns | 21 |
| Primary keys | 12 |
| Foreign keys | 16 |
| Alternate keys | 2 |
| Composite primary keys | 3 |
| Identity columns | 8 |
| Explicit defaults | 4 |
| Baseline check conditions | 14 |
| Automatic primary key indexes | 12 |
| Explicit unique expression indexes | 2 |
| Explicit partial unique indexes | 1 |
| Additional FK indexing candidates | 13 |

Surrogate identifiers use `INTEGER GENERATED ALWAYS AS IDENTITY`. Prices and freight use `NUMERIC(12,2)` in BRL; percentage discounts use `NUMERIC(5,2)`. Country codes use ISO 3166-1 alpha-3. Country and category names are unique after trimming and case normalization. Referential actions restrict deletion by default, with cascading deletion limited to the lines and carrier associations of an eligible pending order. The CEO is identified explicitly and limited to one active incumbent by the database design. Additional index candidates will be evaluated against a representative workload.

[Physical design specification](docs/physical-design.md)

### Table inventory

| Table | Data classification |
| --- | --- |
| `countries` | Reference |
| `categories` | Reference |
| `customers` | Master |
| `employees` | Master |
| `shippers` | Master |
| `suppliers` | Master |
| `products` | Master |
| `orders` | Transactional |
| `order_details` | Transactional |
| `employee_supervisors` | Associative |
| `product_suppliers` | Associative |
| `order_shippers` | Associative / Transactional |

### Design decisions

- A single order can contain multiple lines of the same product, with independent quantities, transaction prices and discounts.
- Historical line prices and order delivery addresses do not change when master data changes.
- Former employees and products referenced by historical orders are protected from improper deletion.
- Supplier, carrier and reporting relationships are represented by associative tables with composite primary keys.
- Minimum participation, organizational cycles, stock allocation and conditional deletion require validation beyond ordinary foreign keys and row-level checks.
- Stock is deducted when an order is accepted. Pending-order changes adjust the allocation, and cancellation restores the allocated stock once.
- Dispatch applies to the entire order; multiple carriers do not represent separate shipment events.
- Pending, dispatched and cancelled states are derived from order dates. Dispatched and cancelled orders are retained.
- Delivery postal codes are optional to accommodate international addresses.

The business policies and implementation boundaries are recorded in [Implementation decisions](docs/implementation-decisions.md). The database constraints and transactional enforcement still need to be implemented and tested.

## Tools and workflow

| Tool | Use |
| --- | --- |
| PostgreSQL | Relational database |
| SQL | Schema definition, data manipulation, queries and tests |
| pgAdmin 4 | Local database administration |
| Draw.io | ER diagrams using Crow's Foot notation |
| Jira | Kanban board and task tracking |
| Git / GitHub | Version control, task branches and pull requests |

The project follows a task-based workflow in Jira: To Do, In Progress, In Review, Done. Each repository change is associated with a Jira ticket, developed in a dedicated branch and reviewed in a pull request. Naming conventions and the Definition of Done are described in [conventions.md](docs/conventions.md).

## Roadmap

| Phase | Status |
| --- | --- |
| Project setup and conventions | Completed |
| Source ERP model analysis | Completed |
| Requirements and business rules | Completed |
| Conceptual data modeling | Completed |
| Logical data modeling | Completed |
| Normalization review (HF-32) | Completed |
| Physical data modeling (HF-33) | Completed |
| Create data dictionary (HF-34) | Completed |
| Review database implementation decisions (HF-35) | Documentation and diagram reconciliation |
| PostgreSQL schema and table implementation | Planned |
| Sample data generation and loading | Planned |
| Integrity and business rule testing | Planned |
| Indexing and query optimization | Planned |
| Business queries and views | Planned |
| Final documentation | Planned |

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
└── README.md
```

The tree describes the documentation available at the HF-35 handoff. SQL scripts will be added under `sql/ddl/`, `sql/dml/`, `sql/queries/` and `sql/views/`, with validation scripts under `tests/`, when their respective tasks are carried out.

## Documentation

| Document | Contents |
| --- | --- |
| [Project conventions](docs/conventions.md) | Naming, SQL standards, repository workflow and Definition of Done |
| [Source ERP model analysis](docs/source-model-analysis.md) | Original model, limitations and improvements |
| [Project requirements](docs/requirements.md) | Functional and non-functional requirements, scope |
| [Business rules](docs/business-rules.md) | Rules, questionnaire, decision register and test scenarios |
| [Data dictionary](docs/data-dictionary.md) | Column definitions, logical domains, PostgreSQL types and key properties |
| [Normalization review](docs/normalization-review.md) | Functional dependencies, normal forms and NR-001 |
| [Physical design](docs/physical-design.md) | PostgreSQL specifications, constraints, referential actions and index candidates |
| [Implementation decisions](docs/implementation-decisions.md) | HF-35 policy decisions, lifecycle semantics and enforcement plan |

## Database implementation

A local PostgreSQL database named `hungry-foods` has been created in pgAdmin. The target database naming convention is `hungry_foods`; verify the actual name and connection before deployment. The application schema is `erp`. The application schema, tables, SQL constraints, sample data and validation scripts have not yet been implemented. Setup instructions and the script execution order will be documented during the implementation phase.

## Future work

Once the transactional database is implemented, it may be used as a source for a separate data engineering project involving ETL/ELT, data quality checks, dimensional modeling and business intelligence.
