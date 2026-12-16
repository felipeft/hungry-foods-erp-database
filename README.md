# Hungry Foods — ERP Database

A relational database engineering project focused on designing and implementing a PostgreSQL database for a fictional food distribution company.

**Project status:** In development — Conceptual Data Modeling  
**Database workload:** OLTP (Online Transaction Processing)  
**Current focus:** Designing the Conceptual Entity-Relationship Diagram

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
| Conceptual | Represent business entities, relationships, cardinality, and optionality independently of database technology. | In progress |
| Logical | Define attributes, primary and foreign keys, associative entities, and normalized relational structures. | Planned |
| Physical | Translate the logical model into PostgreSQL-specific data types, constraints, defaults, and implementation details. | Planned |

### Conceptual Data Model

The conceptual data model represents the core business entities,
their relationships, cardinalities, and participation constraints.

![Conceptual Data Model](docs/diagrams/conceptual-data-model.drawio.png)

### Logical Data Model

The logical data model translates the conceptual model
into 12 relational entities, defining attributes, primary
keys, foreign keys, alternate keys, and associative
relationships.

![Logical Data Model](docs/diagrams/logical-data-model.drawio.png)

### Preliminary Entity Inventory

The following entities have been identified during source model analysis and requirements engineering. The relational design is preliminary and may evolve as cardinalities, normalization, and outstanding business decisions are reviewed.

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
| `employee_supervisors` | Associative | Proposed resolution of the employee supervision relationship. |
| `product_suppliers` | Associative | Proposed resolution of the many-to-many supplier relationship. |
| `order_shippers` | Transactional / Associative | Proposed resolution of the many-to-many shipping relationship. |

### Key Design Considerations

- Separation of order-level and order-line data to preserve their distinct granularities.
- Support for multiple products per order and repeated products on separate order lines.
- Support for many-to-many relationships involving suppliers, transporters, and employee supervision.
- Preservation of transaction-specific prices and delivery addresses independently of later master data changes.
- Protection of records referenced by historical transactions.
- Validation of inventory availability, monetary values, quantities, and date consistency.

Some implementation-sensitive rules, including hierarchy cycle prevention, minimum relationship participation, and stock validation, require further review before the physical model is finalized.

Conceptual, logical, and physical diagrams will be published in `docs/diagrams/` as their respective modeling tasks are completed.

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
| Conceptual data modeling | In progress |
| Logical data modeling | Planned |
| Normalization review | Planned |
| Physical data modeling | Planned |
| Final database model review | Planned |
| PostgreSQL schema and database implementation | Planned |
| Sample data generation and population | Planned |
| Data integrity and business rule testing | Planned |
| Indexing and query performance optimization | Planned |
| Business queries, views, and analytical exploration | Planned |
| Final technical documentation | Planned |

## Repository Structure

Current repository structure:

```text
hungry-foods/
├── docs/
│   ├── conventions.md
│   ├── source-model-analysis.md
│   ├── requirements.md
│   └── business-rules.md
└── README.md
```

As development progresses, the repository is expected to include the following directories:

| Directory | Intended contents |
| --- | --- |
| `docs/diagrams/` | Editable Draw.io files and exported database diagrams. |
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

## Project Status

The project is currently in the **Database Modeling** phase, working on the **Design conceptual data model** task.

The initial project setup, source model analysis, and requirements documentation have been completed. The current objective is to represent the identified business entities and their relationships in a conceptual Entity-Relationship Diagram (ERD), including cardinality and mandatory or optional participation.

The PostgreSQL database environment has been initialized, but the application schema, tables, constraints, sample datasets, and SQL queries are not yet implemented. Database setup and execution instructions will be added once the version-controlled implementation scripts are available.

## Future Extensions

Although the current project focuses on database engineering and transactional systems, the completed ERP database may serve as a source system for a future data engineering project involving:

- Data ingestion and ETL/ELT pipelines.
- Data quality validation and transformation.
- Dimensional modeling and data warehousing (OLAP).
- Business intelligence dashboards and analytical reporting.

These extensions are not part of the current implementation scope.

