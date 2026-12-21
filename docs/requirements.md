# Project Requirements

**Project:** Hungry Foods - ERP Database  
**Project type:** Relational database for an ERP system  
**Revision:** HF-35  
**Status:** Requirements and design baseline; implementation pending

## 1. Background

Hungry Foods is a fictional food distribution company. Its ERP database must support customer registration, employees, product sourcing, stock availability, sales orders and their delivery.

The project started with an existing ERP diagram. The source model was analyzed to identify entities, attributes, keys, relationships and structural limitations. The requirements were refined through a business-rule questionnaire, conceptual and logical modeling, normalization, physical design and the HF-35 implementation decision review.

The objective is to implement an operational relational database in PostgreSQL and practice the database development life cycle, including requirement analysis, design, version-controlled implementation, integrity validation and query performance analysis. The project does not intend to reproduce an entire commercial ERP.

## 2. Scope

### 2.1. In scope

- Customer, employee, supplier and shipping company records.
- Geographic reference data and product categories.
- Product catalog, current selling prices, packaging descriptions, available stock and discontinuation status.
- Product sourcing through multiple suppliers and current employee reporting relationships.
- Accepted sales orders with multiple product lines, historical transaction prices and percentage discounts.
- Order-level freight, delivery destinations, multiple assigned carriers, full dispatch and cancellation.
- Transactional inventory allocation and restoration.
- Record lifecycle and referential integrity.
- Synthetic sample data, database integrity tests, business SQL queries and selected views.
- Indexing and performance analysis on a representative workload.

### 2.2. Out of scope

- Application UI, REST API, customer authentication, payment or invoicing workflows.
- Tax calculation, multicurrency accounting and foreign exchange.
- Purchase orders, supplier contracts, warehouse locations, stock lots, expiration dates and a full inventory movement ledger.
- Partial shipments, carrier-specific freight charges, tracking events and returns after dispatch.
- Temporary employee inactivity, future scheduled termination, rehiring, multiple employment periods and historical reporting hierarchies.
- Complete geographic address verification, freight estimation and tax jurisdiction determination.
- ETL/ELT pipelines, a data warehouse or BI application in this repository.

These exclusions define the scope of the current portfolio project. Adding one of these features may require a separate requirements and modeling review.

## 3. Business users and data responsibilities

The following roles describe the information needs of a fictional distribution operation. They are not an implemented application authorization model.

| Role / area | Primary responsibilities |
| --- | --- |
| Sales | Register customers, accept orders, specify order lines, prices, discounts and destinations. |
| Human resources / management | Register employees, maintain current reporting relationships, record departures and CEO succession. |
| Product and sourcing | Maintain categories, product catalog, stock availability and supplier associations. |
| Logistics | Assign carriers, record freight and full dispatch, coordinate cancellation before dispatch. |
| Reporting | Analyze orders, quantities, revenue, discounts, freight, stock and historical sales records. |
| Database development / administration | Implement the schema, constraints and controlled database operations; manage test data, indexing and reproducible scripts. |

## 4. Functional requirements

Each requirement has an identifier and a reference to the corresponding [Business Rules](business-rules.md). The rule document retains the original questionnaire and specifies the exact business constraints.

### 4.1. Reference and master data

| ID | Requirement | Business rules |
| --- | --- | --- |
| FR-001 | Maintain a geographic reference catalog, using approved ISO 3166-1 alpha-3 codes. Country names must be unique under trimmed, case-insensitive comparison. | BR-004, BR-038, BR-049 to BR-050, BR-059 to BR-060 |
| FR-002 | Register customers independently of orders, including a required name, telephone number and country; allow optional contact/address data and shared telephone numbers. | BR-001 to BR-006 |
| FR-003 | Register employees with identity, current job information, country and effective employment dates. Enforce a minimum hiring age of 16 and retain former employees. | BR-007 to BR-012, BR-049, BR-054, BR-067 |
| FR-004 | Maintain the current organizational hierarchy with multiple direct supervisors, exactly one active CEO when active employees exist, no CEO supervisor, and no self-reference or cycle. Update reporting relationships atomically on departure or succession. | BR-009 to BR-010, BR-062, BR-068 |
| FR-005 | Maintain product categories with unique names after trimming and case normalization. Each product has one category; a category cannot remain empty in a committed state. | BR-013 to BR-014, BR-055, BR-061, BR-070 |
| FR-006 | Maintain supplier registrations with country references and many-to-many product associations. Each product must have at least one supplier, and each supplier at least one product. | BR-015 to BR-016, BR-059, BR-070 |
| FR-007 | Maintain registered products with catalog price, available stock, optional packaging description, category and discontinuation flag. Permit sales of discontinued products only within available stock. | BR-017 to BR-021, BR-052 |
| FR-008 | Maintain shipping company registrations and country references independently of order assignments. | BR-040, BR-050 |

### 4.2. Sales, inventory and delivery

| ID | Requirement | Business rules |
| --- | --- | --- |
| FR-009 | Create an accepted order with exactly one customer, one active responsible employee at assignment, at least one line and at least one carrier. Create the required records in a single valid transaction. | BR-002, BR-008, BR-023, BR-035, BR-041, BR-068, BR-070 |
| FR-010 | Store each individual product occurrence as its own order line. Allow repeated occurrences of the same product and require a positive whole-unit quantity. | BR-022 to BR-027 |
| FR-011 | Store a finite positive transaction unit price and a discount from 0% to 100% independently of catalog price. Use BRL, round net line amounts to two decimals, sum rounded lines and add freight once. | BR-028 to BR-033, BR-051, BR-063 to BR-064 |
| FR-012 | Aggregate requested quantities by product, including repeated lines. Deduct stock at acceptance, apply net quantity changes on pending-order edits and reject operations that would create negative available stock. | BR-019, BR-021, BR-034 to BR-036 |
| FR-013 | Store the order-specific recipient and destination. Require address, city and country; permit international destinations and absent region or postal code. Preserve the destination when customer registration changes. | BR-006, BR-037 to BR-039, BR-047, BR-066 |
| FR-014 | Allow multiple carrier assignments with one order-level freight total, including zero freight. Record only one full-order dispatch date, not independent shipments. | BR-040 to BR-048 |
| FR-015 | Derive order state from dispatch and cancellation dates. Permit pending-order edits or transition to dispatched/cancelled; reject conflicting dates and terminal-state changes. | BR-045 to BR-046, BR-056, BR-067, BR-069 |
| FR-016 | Cancel an accepted pending order atomically, restoring its allocated stock exactly once while retaining the order, lines and carrier assignments. Dispatch must not deduct stock a second time. | BR-036, BR-058, BR-069 |
| FR-017 | Permit administrative deletion only for an eligible erroneous pending order. Restore stock and remove its lines and carrier assignments atomically. Preserve dispatched and cancelled orders, former employees and protected historical references. | BR-052 to BR-058, BR-068 to BR-069 |

### 4.3. Reporting and database operations

| ID | Requirement | Basis |
| --- | --- | --- |
| FR-018 | Retrieve customer order history, product sales, employee order responsibility, category and supplier associations, delivery destinations and carrier assignments through relational queries. | Data model; BR-007, BR-013, BR-015, BR-037 to BR-042 |
| FR-019 | Derive merchandise totals, order totals and quantities from transaction records, including historical unit prices and percentage discounts. Exclude cancelled orders from ordinary sales aggregates and distinguish accepted demand from dispatched sales. | BR-032, BR-051, BR-063, BR-069 |
| FR-020 | Provide synthetic data and reproducible validation cases covering normal operations, rejected operations, relationship constraints and concurrent inventory changes. | Project testing objective |
| FR-021 | Provide schema creation and deployment scripts in a documented dependency order. Keep implementation, tests and performance work traceable to Jira tickets and repository commits. | Project conventions |

## 5. Non-functional requirements

| ID | Requirement | Acceptance approach |
| --- | --- | --- |
| NFR-001 | Relational integrity: define a primary key for each relation, maintain valid foreign keys, enforce applicable uniqueness and explicitly constrain domain values. | Inspect the actual schema and execute positive and negative integrity tests. |
| NFR-002 | Consistency: protect mandatory participation, inventory, order lifecycle and reporting hierarchy across multi-row and multi-table transactions. | Test complete transactions, invalid intermediate/final states, rollback and concurrent operations. |
| NFR-003 | Historical accuracy: retain the agreed transaction price, discount, delivery facts and protected references after master-data changes. | Change catalog/customer data and confirm historical queries remain consistent. Test terminal-order protections. |
| NFR-004 | Input quality: reject blank required text, invalid country references, invalid effective dates, fractional quantities and numeric values that would lose precision during conversion. | Test null, blank, scale, range, date and raw-input boundary cases using the controlled write interface. |
| NFR-005 | Concurrency and atomicity: prevent overselling, duplicate restoration, simultaneous incompatible order transitions and invalid committed reporting graphs. | Run competing transactions and verify committed invariants after success, failure and rollback. |
| NFR-006 | Reproducibility: use version-controlled PostgreSQL SQL scripts with documented prerequisites, execution order and known limitations. | Recreate the schema and load sample data in an empty development database using the documented sequence. |
| NFR-007 | Maintainability: follow English snake_case names, named constraints and repository conventions. Maintain the conceptual, logical and physical models and data dictionary. | Review schema, documentation and diagram consistency in each relevant pull request. |
| NFR-008 | Performance: choose indexes based on actual query patterns, data distribution and measured plans; avoid unnecessary duplicate indexes. | Compare representative query execution plans, statistics, buffer usage and index cost before and after tuning. |
| NFR-009 | Controlled access: prevent ordinary write operations from bypassing business validation and do not commit credentials or personal records to the repository. | Review role/permission design, use synthetic data and test attempted bypasses. |
| NFR-010 | Portability within the selected stack: document the PostgreSQL version, encoding, collation, time zone and actual database/schema names used for development. | Verify the environment before deployment and record any PostgreSQL-specific dependencies. |

No production SLA, throughput target, retention period or production access-control deployment is specified for this project. Performance conclusions must be limited to the measured workload.

## 6. Data requirements and constraints

The application schema is `erp`. The current design consists of the following 12 relations.

| Classification | Relations |
| --- | --- |
| Reference data | countries, categories |
| Master data | customers, employees, shippers, suppliers, products |
| Transactional data | orders, order_details |
| Associative entities | employee_supervisors, product_suppliers, order_shippers |

The data model preserves one record per registered entity, one per accepted order, one per individual order line and one per association pair. Repeated order-product pairs are allowed. The three associative tables use composite primary keys.

The current logical/physical design contains 70 attributes, 12 primary keys, two alternate keys and 16 foreign-key relationships. Country and category names use their specified comparison policy. The CEO and order statuses have distinct semantics: the CEO role is stored explicitly, but active employment and order status are derived.

Column-level definitions and nullability are in [Data Dictionary](data-dictionary.md). Physical types, keys, default values, checks and indexes are in [Physical Design](physical-design.md).

## 7. Acceptance and traceability

Requirements are specified, not yet verified by an implementation. The following evidence is expected as the project progresses.

| Deliverable | Evidence |
| --- | --- |
| Requirements and modeled scope | This document, business rules, source analysis and the three Draw.io models. |
| Normalization | Review of functional dependencies and the 3NF assessment, including NR-001 and HF-35 refinements. |
| Schema and integrity | Version-controlled DDL; verification of all tables, keys, domains, constraints and required indexes. |
| Business operations | Successful and rejected transactions for participation, stock, cancellation, dispatch, employee hierarchy and historical retention. |
| Synthetic data and reporting | Reproducible sample data, representative queries and documented view semantics. |
| Performance | Representative execution plan comparisons and justification for retained performance indexes. |
| Final project | Updated documentation, reviewed pull requests and recorded test results. |

Implementation decisions are tracked separately from requirements. A requirement is not considered fulfilled solely because the database diagram or documentation describes it.

## 8. Related documentation

- [Source model analysis](source-model-analysis.md)
- [Business rules](business-rules.md)
- [Conceptual model](diagrams/conceptual-data-model.drawio)
- [Logical model](diagrams/logical-data-model.drawio)
- [Normalization review](normalization-review.md)
- [Data dictionary](data-dictionary.md)
- [Physical design](physical-design.md)
- [Implementation decisions](implementation-decisions.md)
- [Project conventions](conventions.md)
