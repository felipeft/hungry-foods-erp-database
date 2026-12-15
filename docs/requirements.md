# Project Requirements

**Project:** Hungry Foods – ERP Database  
**Epic:** Database Modeling  
**Task:** Define business rules and requirements  
**Status:** Draft for review — questionnaire responses recorded; outstanding decisions identified

## 1. Purpose

Hungry Foods is a PostgreSQL relational database project simulating the transactional data layer of a food distribution ERP. Its purpose is to support customer, employee, product, supplier, inventory, order, and shipping records while preserving data integrity and historical commercial information.

This document specifies what the database must support and establishes the boundaries of the first release. It does not define the final table structure or provide SQL implementation scripts.

## 2. References and decision precedence

- [Project Conventions](conventions.md): technical and development standards.
- [Source ERP Model Analysis](source-model-analysis.md): baseline model, identified issues, and earlier design proposals.
- [Business Rules](business-rules.md): domain rules, questionnaire decisions, and outstanding clarifications.

The requirements are derived from the source ERP analysis and the subsequent 37-question requirements exercise. Explicit responses in that exercise supersede conflicting preliminary proposals in the source analysis. Where a response remains ambiguous, the business rules document records the ambiguity instead of treating a recommendation as approved.

## 3. Project objectives

- Design a relational model that reflects the agreed business requirements.
- Separate reference data, master data, and transactional data at appropriate grains.
- Maintain accurate associations among customers, employees, products, suppliers, orders, and shipping companies.
- Preserve historical sale prices, discounts, and delivery destinations.
- Support basic inventory validation and commercial reporting.
- Produce a reproducible, documented, and tested PostgreSQL database suitable for a technical portfolio.

## 4. Functional requirements

| ID | Requirement | Related business rules |
| --- | --- | --- |
| FR-001 | Support the registration and maintenance of customers, including contact and country information. | BR-001–006, BR-053 |
| FR-002 | Support employee records, employment dates, and active/inactive status. | BR-007–012, BR-054 |
| FR-003 | Represent direct employee reporting relationships, including multiple supervisors and the top-level CEO exception, subject to hierarchy clarification. | BR-009–010 |
| FR-004 | Support supplier records and associations between suppliers and products, including products sourced from multiple suppliers. | BR-015–016 |
| FR-005 | Support product records, catalog prices, packaging information, and discontinued status. | BR-017–021 |
| FR-006 | Support product categories, with exactly one category per product. | BR-013–014, BR-055 |
| FR-007 | Maintain basic whole-unit inventory balances and prevent orders exceeding available stock. | BR-019, BR-034 |
| FR-008 | Support shipping company records and associate one or more shipping companies with each order. | BR-040–042 |
| FR-009 | Maintain a shared country reference for customer, employee, shipping company, and delivery geography. | BR-004, BR-038, BR-049–050 |
| FR-010 | Register orders belonging to one customer and assigned to one responsible employee. | BR-001–002, BR-007–008, BR-023 |
| FR-011 | Register one or more order lines, allowing the same product to occur on multiple lines. | BR-022–027 |
| FR-012 | Record transaction unit prices and percentage discounts separately from current catalog prices. | BR-028–033 |
| FR-013 | Record shipping assignments, freight charges, dispatch dates, and order-specific delivery destinations. | BR-037–048 |
| FR-014 | Preserve commercial history and prevent prohibited deletion of referenced or dispatched records. | BR-032, BR-039, BR-052–058 |
| FR-015 | Support business queries and views for sales, products, suppliers, customers, inventory, and shipping analysis. | BR-026, BR-032, BR-034, BR-039, BR-051 |

## 5. Non-functional and technical requirements

| ID | Requirement | Verification approach |
| --- | --- | --- |
| NFR-001 | Use PostgreSQL as the relational DBMS. | Execute the versioned database scripts in PostgreSQL. |
| NFR-002 | Enforce referential integrity between related records. | Test valid and invalid references. |
| NFR-003 | Enforce documented data validity and consistency rules. | Test boundary values and rejected operations. |
| NFR-004 | Target Third Normal Form (3NF) and document any intentional deviations. | Review functional dependencies and normalization findings. |
| NFR-005 | Make the database reproducible from version-controlled SQL scripts. | Rebuild the application schema and test data in a clean environment. |
| NFR-006 | Select indexes based on constraints, query patterns, and observed performance. | Review query execution plans for representative workloads. |
| NFR-007 | Maintain technical documentation and editable Draw.io diagrams. | Compare documentation and diagrams with the implemented schema. |
| NFR-008 | Validate business rules with positive and negative SQL tests, including multi-row and transactional cases. | Execute the test suite and record outcomes. |
| NFR-009 | Follow the project conventions for naming, repository organization, SQL, Git, and Jira. | Review changes before merging. |
| NFR-010 | Preserve consistency during multi-step operations and concurrent inventory updates. | Test rollback and competing stock allocations under the chosen inventory policy. |
| NFR-011 | Use synthetic or appropriately anonymized demonstration data and exclude credentials from version control. | Inspect repository content and test fixtures. |

Specific response-time, throughput, availability, retention-duration, and data-volume targets have not been supplied. No production-grade service-level agreement is assumed.

## 6. Scope

### 6.1. In scope

- Conceptual, logical, and physical relational modeling.
- Customer, employee, category, product, supplier, shipping company, and country records.
- Multiple direct supervisors per employee, subject to the CEO and cycle policy.
- Many-to-many product sourcing and order shipping assignments.
- Orders, order lines, historical sale prices, discounts, freight, and delivery destinations.
- Basic stock validation for whole-unit sales, including discontinued products.
- Referential, domain, lifecycle, and transaction-level integrity rules.
- SQL scripts, synthetic seed data, SQL tests, indexes, business queries, and views.
- GitHub documentation and Jira task tracking.

### 6.2. Out of scope for the first release

- Web or mobile interfaces, REST APIs, and application authentication.
- Payroll, human resources workflow, and supplier procurement workflows.
- Payment processing, invoicing, fiscal document issuance, and tax calculation engines.
- Multi-warehouse inventory, advanced inventory valuation, and full stock movement auditing.
- Real-time shipment tracking and external carrier integrations.
- Detailed shipment routing, package-level fulfillment, and partial-delivery tracking unless explicitly added later.
- Automated ETL/ELT pipelines, data warehouses, and BI applications.
- External system integrations, production hosting, and operational service-level guarantees.

An order may be associated with several shipping companies without requiring a full shipment-tracking subsystem. The distinction between carrier assignment and actual dispatch events must be resolved before the logical model is finalized.

## 7. Stakeholders and representative use cases

These are conceptual business actors, not application roles or database permissions.

| Actor | Representative use case |
| --- | --- |
| Sales employee | Register a customer order containing multiple product lines. |
| Inventory operator | Maintain available stock and reject an order that exceeds availability. |
| Product administrator | Maintain categories, catalog prices, suppliers, and discontinued products. |
| Administrative employee | Maintain employee records and reporting relationships. |
| Logistics employee | Assign shipping companies and record freight, destination, and dispatch information. |
| Business analyst | Analyze historical sales, product demand, customer activity, and shipping assignments. |

## 8. Constraints, assumptions, and unresolved details

- PostgreSQL is the selected DBMS, and `erp` is the planned application schema.
- The project models a fictitious company. Employment-age requirements are simulation rules, not a claim of legal compliance.
- The source diagram is a starting point; it is not a complete specification of an existing production database.
- Customer and product names are not unique business identifiers.
- Sale quantities use whole units. Zero is permitted by the questionnaire response, but its intended use and whether an order must contain a positive quantity require confirmation.
- Monetary currency, rounding, precision, stock allocation timing, and detailed dispatch semantics remain open.
- Minimum-participation rules (for example, a category must have products) apply to valid persisted business states; atomic creation of related records is a proposed operational interpretation awaiting confirmation.
- Additional rules and proposed defaults are explicitly distinguished from confirmed decisions in [Business Rules](business-rules.md).

## 9. Modeling and implementation handoff

The conceptual model must represent the required business entities and multiplicities. The logical model must resolve many-to-many associations, identify keys, and establish optionality. The physical model must determine PostgreSQL data types, constraints, indexes, and validation mechanisms.

The requirements do not mandate SQL triggers, stored procedures, or a particular key strategy. These choices must be evaluated in the later modeling and implementation tasks. Rules involving multiple records, aggregate stock, or minimum child counts require particular attention because ordinary foreign keys or row-local checks alone cannot guarantee all of them.

## 10. Requirements review checklist

- [x] Functional requirements documented.
- [x] Non-functional requirements documented.
- [x] First-release scope and exclusions documented.
- [x] Questionnaire decisions and their implications recorded in the business rules document.
- [ ] Outstanding business ambiguities reviewed and resolved or explicitly deferred.
- [ ] Requirements and business rules reviewed for consistency with the target design.
- [ ] Documentation committed, reviewed, and merged into `main`.
- [ ] Pull request linked to the Jira ticket and task closure criteria verified.

No database objects, implementation SQL, or final diagrams are delivered by this task.
