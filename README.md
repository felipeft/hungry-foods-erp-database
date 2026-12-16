# Hungry Foods — ERP Database

A relational database engineering project focused on designing and implementing a PostgreSQL database for a fictional food distribution company.

**Project status:** In development — Normalized Logical Model  
**Database workload:** OLTP (Online Transaction Processing)  
**Current focus:** Preparing the PostgreSQL physical data model

## Overview

Hungry Foods simulates the data layer of an Enterprise Resource Planning (ERP) system for a food distribution company. The project aims to support the company's core business operations, including customer and employee management, product catalogs, suppliers, inventory, sales orders, pricing, shipping, and delivery information.

Rather than simply implementing an existing database diagram, the project follows a structured Database Development Life Cycle (DDLC), starting with the analysis of a reference ERP model, requirements engineering, and business rule definition before progressing through conceptual, logical, and physical data modeling, database implementation, testing, and performance optimization.

The main goal is to demonstrate how business requirements can be translated into a reliable, normalized, maintainable, and well-documented relational database.

## Project Objectives

- Analyze an existing ERP data model and identify structural limitations and improvement opportunities.
- Define functional and non-functional requirements and document business rules.
- Design conceptual, logical, and physical data models.
- Apply relational database design principles and review normalization up to Third Normal Form (3NF).
- Implement a PostgreSQL database using version-controlled SQL scripts.
- Enforce data integrity through keys, constraints, and transactional validation.
- Preserve historical sales information, including prices, discounts, and delivery addresses.
- Develop representative datasets and test business rules and database integrity.
- Evaluate query performance and implement indexes based on actual access patterns.
- Develop SQL queries and views to support business analysis.
- Document design decisions and maintain a reproducible development workflow.

## Business Context and Scope

The database is intended to represent the following business domains:

| Domain | Responsibilities |
| --- | --- |
| Customer Management | Customer registration, contact information, addresses, and geographic references. |
| Employee Management | Employee registration, employment information, organizational hierarchy, and order responsibility. |
| Product Management | Product catalogs, categories, current prices, inventory, and discontinued products. |
| Supplier Management | Supplier registration and associations between products and multiple suppliers. |
| Sales and Orders | Order registration, individual order lines, quantities, historical prices, and discounts. |
| Shipping and Delivery | Shipping companies, order transportation, freight costs, shipping dates, and delivery destinations. |
| Reference Data | Standardized geographic information and product classification. |

The current version focuses on the relational database layer. A graphical interface, REST API, authentication system, payment processing, tax calculation engine, automated ETL pipelines, and analytical data warehouse are outside the current scope.

## Data Modeling

The project uses three complementary levels of data modeling:

| Model | Purpose | Status |
| --- | --- | --- |
| Conceptual | Represent business entities, relationships, cardinality, and optionality independently of database technology. | Completed |
| Logical | Define attributes, primary and foreign keys, associative entities, and normalized relational structures. | Completed |
| Physical | Translate the logical model into PostgreSQL-specific data types, constraints, defaults, and implementation details. | Planned |

### Conceptual Data Model

The conceptual data model represents nine business entities and 13 relationships, including their cardinalities and participation constraints.

![Conceptual Data Model](docs/diagrams/conceptual-data-model.drawio.png)

### Logical Data Model

The normalized logical model translates the conceptual model into 12 relational entities with 68 attributes, 12 primary keys (including three composite primary keys), two alternate keys, and 16 foreign-key relationships. Six relationships are identifying and ten are non-identifying.

![Logical Data Model](docs/diagrams/logical-data-model.drawio.png)

### Normalization Review (HF-32)

All 12 relations were evaluated against the first three normal forms (1NF, 2NF, and 3NF), using their documented candidate keys, data grain and functional dependencies. The approved refinement (NR-001) removes the stored employee status attribute `is_active` and derives active status from the effective `termination_date`. The target logical model satisfies 3NF under the documented business rules and scope assumptions. This is a design-level review, not evidence of implemented constraints or executed database tests.

See the [Normalization Review](docs/normalization-review.md) for the analysis, counterexamples, and physical-design handoff.

### Entity Inventory

The following 12 relations form the normalized logical baseline. Physical-design decisions and unresolved operational rules may still require refinement.

| Entity | Data classification | Purpose |
| --- | --- | --- |
| `countries` | Reference | Standardized country information. |
| `categories` | Reference | Product classification. |
| `customers` | Master | Customer registration and contact information. |
| `employees` | Master | Employee registration and organizational information. |
| `suppliers` | Master | Product supplier registration. |
| `products` | Master | Product catalogs, current prices, and inventory information. |
| `shippers` | Master | Shipping company registration. |
| `orders` | Transactional | Order-level commercial and delivery information. |
| `order_details` | Transactional | Individual order lines, quantities, prices, and discounts. |
| `employee_supervisors` | Associative | Direct employee-supervisor relationships. |
| `product_suppliers` | Associative | Product-supplier associations. |
| `order_shippers` | Transactional / Associative | Order-carrier assignments. |

### Key Design Considerations

- Separation of order-level and order-line data to preserve their distinct granularities.
- Support for multiple products per order and repeated products on separate order lines.
- Support for many-to-many relationships involving suppliers, transporters, and employee supervision.
- Preservation of transaction-specific prices and delivery addresses independently of later master data changes.
- Employee status derived from effective termination dates, with former employees retained for historical references.
- Protection of records referenced by historical transactions.
- Validation of inventory availability, monetary values, quantities, and date consistency.

Some implementation-sensitive rules, including hierarchy cycle prevention, minimum relationship participation, and stock validation, require further review before the physical model is finalized.

The conceptual and logical diagrams are maintained in `docs/diagrams/` as editable Draw.io files and PNG exports. The physical diagram will be added during physical modeling.

## Technologies and Tools

| Technology | Purpose |
| --- | --- |
| PostgreSQL | Relational database management system (RDBMS). |
| SQL | Schema definition, data manipulation, queries, integrity validation, and performance analysis. |
| pgAdmin 4 | Database administration and interactive SQL development. |
| Draw.io (diagrams.net) | Conceptual, logical, and physical data modeling using Crow's Foot notation. |
| Jira | Kanban-based project management, task tracking, and acceptance criteria. |
| Git | Version control and task-based branching. |
| GitHub | Repository hosting, documentation, and pull request reviews. |
| Markdown | Technical documentation and design decision records. |

## Development Methodology

Development follows a structured DDLC supported by a Kanban workflow in Jira. Work is organized into Epics and Tasks, with defined deliverables and acceptance criteria.

The task lifecycle is:

`To Do → In Progress → In Review → Done`

Repository changes are organized into task-specific branches, documented with Conventional Commits and Jira ticket identifiers, reviewed through pull requests, and merged into the `main` branch after validation.

The development process emphasizes traceability between business requirements, modeling decisions, SQL implementation, and validation tests.

## Project Roadmap

| Phase / Milestone | Status |
| --- | --- |
| Project setup and technical conventions | Completed |
| Source ERP model analysis | Completed |
| Requirements engineering and business rules documentation | Completed |
| Conceptual data modeling | Completed |
| Logical data modeling | Completed |
| Normalization review (HF-32) | Completed — design analysis and approved refinement |
| Physical data modeling | Next |
| Final database model review | Planned |
| PostgreSQL schema and database implementation | Planned |
| Sample data generation and population | Planned |
| Data integrity and business rule testing | Planned |
| Indexing and query performance optimization | Planned |
| Business queries, views, and analytical exploration | Planned |
| Final technical documentation | Planned |

## Repository Structure

Repository structure for the HF-32 deliverables:

```text
hungry-foods-erp-database/
├── docs/
│   ├── diagrams/
│   │   ├── conceptual-data-model.drawio
│   │   ├── conceptual-data-model.drawio.png
│   │   ├── logical-data-model.drawio
│   │   └── logical-data-model.drawio.png
│   ├── conventions.md
│   ├── source-model-analysis.md
│   ├── requirements.md
│   ├── business-rules.md
│   ├── data-dictionary.md
│   └── normalization-review.md
└── README.md
```

As development progresses, the repository is expected to include the following directories:

| Directory | Intended contents |
| --- | --- |
| `docs/decisions/` | Significant design decisions and their rationale. |
| `sql/ddl/` | Schema, table, constraint, and index definitions. |
| `sql/dml/` | Sample data population and data manipulation scripts. |
| `sql/queries/` | Business-oriented SQL queries and analytical examples. |
| `sql/views/` | Reusable database views. |
| `tests/` | SQL scripts for integrity and business rule validation. |

These directories will be introduced as their corresponding deliverables are developed.

## Documentation

| Document | Description |
| --- | --- |
| [Project Conventions](docs/conventions.md) | Naming conventions, SQL standards, repository organization, Git workflow, and Definition of Done. |
| [Source ERP Model Analysis](docs/source-model-analysis.md) | Analysis of the original ERP model, entity inventory, relationships, limitations, and proposed improvements. |
| [Project Requirements](docs/requirements.md) | Functional and non-functional requirements, project scope, and limitations. |
| [Business Rules](docs/business-rules.md) | Business behavior, relationship requirements, historical data preservation, validation rules, and open decisions. |
| [Data Dictionary](docs/data-dictionary.md) | Detailed entity and attribute definitions, logical domains, keys, nullability, uniqueness, relationships, and business rule traceability. |
| [Normalization Review](docs/normalization-review.md) | Functional dependency analysis, 1NF–3NF assessment, anomaly investigation, and approved structural refinements. |

## Project Status

The project is in the **Database Modeling** phase. Project setup, source model analysis, requirements engineering, conceptual modeling, logical modeling, and the normalization analysis have been completed. HF-32 establishes the approved normalized logical target; its artifact reconciliation and pull-request review must be completed before the baseline is merged.

The next task is **Design physical data model**, which will translate the normalized logical model into PostgreSQL-specific data types, identity strategies, constraints, defaults, referential actions, and other implementation decisions. Outstanding operational rules remain tracked in the business rules and data dictionary.

The PostgreSQL database environment has been initialized, but the application schema, tables, constraints, sample datasets, and SQL queries are not yet implemented. Database setup and execution instructions will be added once the version-controlled implementation scripts are available.

## Future Extensions

Although the current project focuses on database engineering and transactional systems, the completed ERP database may serve as a source system for a future data engineering project involving:

- Data ingestion and ETL/ELT pipelines.
- Data quality validation and transformation.
- Dimensional modeling and data warehousing (OLAP).
- Business intelligence dashboards and analytical reporting.

These extensions are not part of the current implementation scope.
