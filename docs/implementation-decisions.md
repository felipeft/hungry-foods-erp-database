# Database Implementation Decisions

**Project:** Hungry Foods - ERP Database  
**Epic:** Database Implementation  
**Jira tasks:** HF-35 - Review database implementation decisions; HF-45 - Create initial database indexes  
**Status:** Business policies resolved; initial indexes implemented and functionally validated; HF-45 regression pending

## 1. Purpose

HF-35 closed the business-policy questions carried over from the modeling epic before the first schema and table scripts were written. HF-45 adds the implementation decision for reference-name collation and records the initial index selection and validation. It records the choices that affect constraints, transaction boundaries, lifecycle operations, indexes and tests.

Requirements describe what the database must support. The [business rules](business-rules.md) specify valid business behavior, the [data dictionary](data-dictionary.md) defines each attribute, and the [physical design](physical-design.md) specifies PostgreSQL storage and integrity structures. This document records why the implementation policies were selected and what must be handled beyond ordinary table definitions.

The decisions below specify the approved policies. The HF-45 follow-up in Sections 9 and 11 records the verified index implementation and test results; other policies require their own implementation evidence.

## 2. Decision register

The OD identifiers are retained from the original decision register so that earlier design documents remain traceable. Previously resolved decisions OD-001 and OD-002 are included for completeness.

| ID | Subject | Selected policy | Rationale |
| --- | --- | --- | --- |
| OD-001 | Reporting hierarchy | Multiple active supervisors; no supervisor for the CEO; no self-reference or cycle. | Represents a real reporting graph without using an artificial CEO self-reference. |
| OD-002 | Line quantities | Positive whole units; reject zero, negative and fractional input. | An order line must represent an actual quantity of a product, including fully discounted goods. |
| OD-003 | Minimum participation | Validate mandatory associations at the end of atomic operations. | Parent rows and their first required children may need to be inserted together; immediate child-count checks would reject legitimate creation workflows. |
| OD-004 | Shipping | Full-order dispatch, multiple carrier assignments, one order freight total. | Supports multiple logistics providers without introducing partial-shipment entities or per-carrier charges. |
| OD-005 | Inventory | Deduct at acceptance; adjust pending allocations by difference; restore once on cancellation or eligible deletion. | Keeps available stock meaningful from the moment an order is accepted and avoids allocating the same units twice. |
| OD-006 | Monetary values | BRL, exact decimal input, positive prices, percentage discounts and rounded line-level net amounts. | Produces consistent totals without floating-point or multicurrency ambiguity. |
| OD-007 | Record lifecycle | Retain former employees and terminal sales records; allow edits and exceptional deletion only for pending orders. | Preserves transaction history without preventing controlled correction of orders recorded in error. |
| OD-008 | Reference domains | ISO alpha-3 catalog; trimmed, case-insensitive unique country/category names; nonblank required text; optional delivery postal code; effective dates. | Avoids duplicate reference names, accommodates international addresses and prevents invalid effective events. |
| OD-009 | CEO identification | Explicit is_ceo flag; at most one through a partial unique index; exactly one when an active workforce exists. | Separates the organizational role from employment status and ambiguous free-text titles. |

All nine items have an agreed business policy. Technical enforcement, permission grants and tests are tracked in the relevant implementation tasks; HF-45 refines OD-008 without changing the approved business comparison policy.

## 3. Data model refinements

No table, key relationship or relationship cardinality is added or removed.

| Relation | Modification | Physical definition | Reason |
| --- | --- | --- | --- |
| employees | Add is_ceo | BOOLEAN, NOT NULL, DEFAULT FALSE | Identify the current CEO as an independent business fact. |
| orders | Add cancel_date | DATE, nullable, no explicit default | Distinguish cancelled orders from pending and dispatched orders. |
| orders | Change delivery_postal_code to optional | TEXT, nullable, no explicit default | Support destinations that do not use postal codes. |
| countries | Refine country_name uniqueness | Required TEXT, explicit unique expression index over the lowercase trimmed value | Enforce the business comparison policy. |
| categories | Refine category_name uniqueness | Required TEXT, explicit unique expression index over the lowercase trimmed value | Enforce the business comparison policy. |

Three new specific check conditions are added to the HF-33 baseline: the CEO must be active; cancellation cannot precede placement; dispatch and cancellation dates cannot both be populated. The partial unique CEO index is independent of the two alternate candidate keys.

| Metric | HF-33 baseline | HF-35 target |
| --- | ---: | ---: |
| Tables | 12 | 12 |
| Columns | 68 | 70 |
| Mandatory columns | 49 | 49 |
| Nullable columns | 19 | 21 |
| Primary keys | 12 | 12 |
| Composite primary keys | 3 | 3 |
| Alternate keys | 2 | 2 |
| Foreign keys | 16 | 16 |
| Identity columns | 8 | 8 |
| Explicit defaults | 3 | 4 |
| Specific check conditions in diagram | 11 | 14 |
| Automatic PK indexes | 12 | 12 |
| Automatic ordinary UNIQUE indexes | 2 | 0 |
| Explicit unique expression indexes | 0 | 2 |
| Explicit partial unique indexes | 0 | 1 |
| Additional FK index candidates | 13 | 13 |

NR-001 remains valid. The separate is_active flag is not reintroduced, and order state is not stored as an additional attribute. The [normalization follow-up](normalization-review.md#12-hf-35-follow-up-normalization-assessment) records the effect of the changes on functional dependencies.

## 4. Minimum participation and transaction boundaries

Every committed business state must satisfy the following cardinality minima.

| Parent | Required dependent records |
| --- | --- |
| categories | At least one product |
| products | At least one product-supplier association |
| suppliers | At least one product-supplier association |
| orders | At least one order line and at least one carrier assignment |
| Active non-CEO employee | At least one active direct supervisor |

The CEO has no superior. Countries, customers, shippers and employees may exist without orders where their other participation requirements are met.

A new category or supplier may need to be created in the same transaction as its first valid product association. Insert parent records before referencing records as required by the foreign keys, then validate the business minima before commit. Apply the same principle to reassignment, removal of associations and deletion of eligible parents. For example, products may be reassigned and an empty category removed in one atomic operation; the category must not be left empty if it remains registered.

It is insufficient to check only when the child is inserted. Consider parent creation, removal, child insertion/update/deletion and concurrent operations affecting the last required relationship. Deferred constraint triggers and controlled transactional routines are candidates for this work. The exact implementation must coordinate concurrent modifications of the same business invariant.

## 5. Employee lifecycle and CEO role

### 5.1. Definitions

| Condition | Meaning |
| --- | --- |
| termination_date is NULL | Active employee |
| termination_date is present | Former employee with an effective departure date |
| is_ceo is TRUE | Current CEO, who must be active |
| is_ceo is FALSE | Employee does not hold the current CEO role |

The company may be initialized without staff. Once there is an active workforce, there must be exactly one CEO in the final committed state. The partial unique index allows at most one TRUE flag. A separate final-state validation is required to prevent a committed workforce without a CEO.

The CEO has no direct supervisor. Every other active employee must have at least one active direct supervisor. Multiple direct supervisors are allowed, but no direct or indirect cycle is valid. Former employees do not participate in the current reporting graph.

### 5.2. Employment events

- Register employees with finite birth and hire dates. Hire only at or after age 16 and do not record a future effective hiring date.
- A new order assignment must use an active employee. A departure does not invalidate the employee reference in earlier orders.
- Retain the employee record when employment ends and record the effective termination date. Do not store an independent active-status flag.
- Remove obsolete reporting associations and ensure remaining active employees have valid supervision in the same transaction.
- On CEO succession, clear the previous role, assign the replacement role, remove the replacement's former supervisor links and reconcile the graph atomically. If the former CEO remains active, they must receive valid supervision. If leaving, record effective termination and remove their outgoing and incoming reporting links.
- Reject a succession or termination that would leave a missing CEO, an inactive supervisor or a cycle. When no active employees remain, no CEO flag may remain TRUE.

The schema stores the current reporting graph, not historical leadership assignments or employment periods. Rehire and future scheduled departures are outside scope.

### 5.3. Enforcement boundary

A row-local CHECK can prohibit an inactive CEO and self-supervision (in the association table). The partial unique index can prevent duplicate CEO flags. A foreign key validates the existence of each referenced employee, but cannot guarantee active status, minimum supervision, an acyclic graph or existence of a CEO.

Those rules need transactional validation across both employees and employee_supervisors. Concurrent graph modifications must use a shared coordination mechanism that makes the cycle/existence check safe. For example, serialized hierarchy updates or a tested serializable transaction protocol can be evaluated when implementing the routines.

## 6. Order lifecycle

### 6.1. State derivation

| State | ship_date | cancel_date |
| --- | --- | --- |
| Pending | NULL | NULL |
| Dispatched | Effective dispatch date | NULL |
| Cancelled | NULL | Effective cancellation date |

A non-null ship_date or cancel_date cannot precede order_date or be in the future when recorded. Both event dates cannot be present on one order.

### 6.2. Allowed operations

| Operation | Source state | Result |
| --- | --- | --- |
| Accept order | New record | Pending order, required lines and carriers established and stock allocated. |
| Edit accepted order | Pending | Pending; adjust stock by net change if quantities or products change. |
| Dispatch | Pending | Dispatched; one full-order dispatch date recorded, no additional stock deduction. |
| Cancel | Pending | Cancelled; restore allocated stock once and retain all associated records. |
| Administrative deletion | Eligible erroneous pending order | Restore allocated stock once, then remove order, lines and carrier assignments atomically. |

Dispatched and cancelled states are terminal for the current scope. Normal operations cannot reopen, cancel a dispatched order, dispatch a cancelled order or edit or delete a terminal order. The protection also applies to its individual order lines and carrier assignments; a direct child update or delete must not bypass the parent state.

Cancellation is not deletion. Cancelled order data is retained for historical and cancellation analysis. The restricted physical deletion operation exists to correct an erroneous pending record, not to erase valid terminal history.

### 6.3. Shipping model

Multiple carrier assignments are allowed. They describe the companies associated with the order, not multiple shipment events.

The model has one dispatch date for the entire order and one total freight cost. Freight is non-negative and may explicitly be zero. Region and postal code are nullable; the recipient, street address, city and country are required. Order-specific delivery attributes are not synchronized retroactively with changes to the customer registration.

## 7. Inventory accounting

The product stock column represents the current available quantity in whole commercial units. It is reduced when an order is accepted, rather than when the order is dispatched. The database does not model a separate reservation table or stock ledger.

### 7.1. Acceptance and pending edits

At acceptance, aggregate all line quantities by product and compare each total to the corresponding available stock. Reject the operation if any requested quantity exceeds availability. Record the order, its lines, its carrier assignments and all stock deductions in one transaction.

For pending edits, compare the old and new aggregate quantities for every affected product. Deduct increases and restore decreases, including lines that are removed or whose product changes. Validate the new allocation before committing any part of the operation.

Example:

| Event | Allocated quantity | Available stock |
| --- | ---: | ---: |
| Initial inventory | 0 | 20 |
| Accept two lines of 2 and 3 units of the same product | 5 | 15 |
| Edit pending order to a total of 8 units | 8 | 12 |
| Reduce pending order to 4 units | 4 | 16 |
| Cancel pending order | 0 | 20 |

The alternative to cancellation at the last step would be full dispatch, leaving available stock at 16. The quantity was already deducted at acceptance.

### 7.2. Cancellation and exceptional deletion

Validate and lock the pending order before changing its lifecycle. Aggregate the stored lines by product and restore the allocation once, within the transaction that records cancellation or performs the permitted deletion. A repeated cancellation or competing cancel/delete/dispatch operation must not restore the same allocation again.

After cancellation, the stored line quantities remain part of the historical record. They do not represent an active allocation. No restoration is performed for an already cancelled or dispatched order. Cascading deletion of a line is not itself the authorization to restore stock.

### 7.3. Concurrency and failure handling

The selected business policy requires an atomic implementation. A proposed implementation pattern is:

1. Protect the affected order against competing lifecycle or line changes.
2. Determine affected products, aggregate quantities and acquire product-row locks in a consistent identifier order.
3. Revalidate eligibility and available balances under the chosen concurrency protocol.
4. Apply all data changes, including inventory differences and state changes, in the same transaction.
5. Validate final invariants; roll back the entire operation if any requirement fails.

Use a consistent stock-update path across acceptance, edits, cancellation, deletion and any controlled stock replenishment/adjustment. Avoid overlapping trigger and routine logic that deducts or restores inventory twice. Ensure ordinary users cannot bypass this protocol through direct stock or line updates. Test concurrent requests, insufficient stock, mid-transaction errors and retry behavior for serialization/deadlock failures. The detailed locking implementation is still to be written and tested.

This model maintains an available balance, not a complete audit trail of stock movements. Purchasing, replenishment workflows, returns and warehouse/lot accounting are possible future extensions.

## 8. Prices, discounts and calculation rules

### 8.1. Storage and input

| Fact | Type | Valid domain |
| --- | --- | --- |
| Catalog unit price | NUMERIC(12,2) | Finite and greater than zero, BRL |
| Transaction unit price | NUMERIC(12,2) | Finite and greater than zero, BRL |
| Freight cost | NUMERIC(12,2) | Finite and at least zero, BRL |
| Discount percentage | NUMERIC(5,2) | 0.00 to 100.00 inclusive; default 0 |
| Order line quantity | INTEGER | Positive whole units |
| Available stock | INTEGER | Non-negative whole units; default 0 |

The transaction price is separate from the current catalog price and may differ from it. A fully discounted line has a positive quantity and positive unit price, with a zero net amount. It still consumes inventory.

Reject non-finite input, out-of-range values, fractional integer input and values that cannot be represented exactly at the declared precision and scale. The validation must take place before a cast or assignment that could coerce the value. Trailing fractional zeros alone do not require rounding when the numeric value is exactly representable. The chosen input interface and lexical format rules will be defined during implementation.

### 8.2. Derived totals

Calculate gross line amount as quantity multiplied by transaction unit price. Reduce it by discount_percentage divided by 100, then round the resulting net amount to two decimal places. Merchandise total is the sum of the already rounded net lines. Add the order freight once for the final order total.

For example:

| Line | Quantity | Unit price (BRL) | Discount | Rounded net (BRL) |
| --- | ---: | ---: | ---: | ---: |
| 1 | 1 | 19.99 | 10.00% | 17.99 |
| 2 | 2 | 8.50 | 0.00% | 17.00 |
| 3 | 1 | 5.00 | 100.00% | 0.00 |
| Merchandise total | | | | 34.99 |
| Freight | | | | 6.20 |
| Order total | | | | 41.19 |

Use exact decimal arithmetic and test the rounding behavior for half-cent cases. Calculated amounts are not stored as independent attributes. Aggregate totals must use a sufficiently wide numeric result; the unit-price storage precision is not a limit on derived sales totals.

Use non-cancelled order lines for accepted-demand reporting and dispatched orders for dispatched-sales reporting. Label the selected population explicitly in queries or views; retain cancelled orders for cancellation reporting. No accounting revenue-recognition, payment, refund, tax or exchange-rate policy is implied.

## 9. Reference data, required attributes and dates

### 9.1. Geographic and text domains

Country codes use the approved ISO 3166-1 alpha-3 catalog, stored as exactly three uppercase ASCII letters in VARCHAR(3). A format check is not a substitute for controlled reference loading. All five geographic references use the same type and require an existing country.

The names of countries and categories must be nonblank and unique after trimming surrounding spaces and case normalization. Use two explicit unique expression indexes; no redundant ordinary UNIQUE constraints are required. Accent distinctions remain significant. HF-45 verified that the default locale could not consistently lowercase accented uppercase characters. The selected implementation applies the deterministic ICU collation `pg_catalog."und-x-icu"` within LOWER. The resulting expressions are `LOWER(BTRIM(country_name) COLLATE pg_catalog."und-x-icu")` and `LOWER(BTRIM(category_name) COLLATE pg_catalog."und-x-icu")`. This collation must be available to the database before executing `sql/ddl/04_create_indexes.sql`. The corrected implementation passed all functional uniqueness tests, including accented case variants. BTRIM removes ordinary surrounding spaces; blank validation, other whitespace and Unicode canonical equivalence remain separate input-quality concerns.

Required text values must be nonblank. Use NULL for missing optional text, not an empty string or a placeholder. Phones, extensions and postal codes are textual identifiers; shared telephone numbers are allowed. The database does not attempt complete international address or phone verification. The exact handling of whitespace beyond ordinary spaces and optional empty input belongs to the input-validation implementation.

### 9.2. Dates

Dates are calendar dates, not timestamps. Record only finite, effective birth, hire, termination, placement, dispatch and cancellation dates. Reject future event dates at the write boundary against the verified business calendar/time-zone policy. Keep local date ordering and minimum age checks in the table design. Verify birthday boundaries, including employees born on February 29, before implementing the age predicate.

The date comparison policy is not a claim of labor-law compliance. It is the fictional business requirement that hiring must occur at age 16 or older.

## 10. Referential actions and enforcement layers

All 16 FKs are required. On update, all references use RESTRICT. On delete, 14 use RESTRICT and only the two order-component relationships use CASCADE:

- orders to order_details
- orders to order_shippers

Authorization of parent-order deletion, stock restoration and terminal-state protection are separate from the referential action. A RESTRICT action only blocks a deletion or key change when referenced; it does not protect unreferenced former employees or guarantee that an identifier is immutable.

| Enforcement layer | Responsibilities |
| --- | --- |
| Column definitions and named constraints | Types, NOT NULL, primary/foreign keys, four explicit defaults, identity columns and the 14 baseline check conditions. |
| Integrity indexes | Two trimmed/case-normalized name indexes and one partial unique CEO index, in addition to 12 PK indexes. |
| Controlled input validation | Original numeric values, required text, NULL representation, effective dates, assignment eligibility and other admission rules before coercion. |
| Transactional operations and final-state validation | Mandatory association minima, CEO existence, the valid reporting graph, lifecycle authorization, stock availability and exactly-once restoration. |
| Permissions and testing | Prevent routine bypasses by unauthorized direct writes; verify behavior, concurrency and rollback. |

The 14 diagram checks do not count supplementary validations required for raw-input or nonblank-text policies. Those may require additional constraints or controlled write logic. Final schema metrics should distinguish the specific diagram conditions from any additional implementation safeguards.

## 11. Indexing decisions

The baseline integrity indexes are mandatory for the selected design. HF-45 selected eight priority FK indexes as the initial operational baseline; their performance benefit remains subject to representative workload measurement.

| Index group | Count | Purpose and HF-45 status |
| --- | ---: | --- |
| Automatic primary key B-tree indexes | 12 | Row identity and composite association uniqueness; preserved |
| Explicit unique expression indexes | 2 | Country and category name comparison policy; installed and corrected to use explicit ICU collation |
| Explicit partial unique index | 1 | At most one active CEO flag; preserved from HF-43 |
| Priority nonunique FK B-tree indexes | 8 | Core join, lookup, reverse-association and referential-action workloads; installed |
| Initial index inventory | 23 | Observed in the erp schema |
| Deferred geographic FK index candidates | 5 | Assess cardinality and representative demand before creation; not included in the initial inventory |

Three FK search prefixes are already supported by the leading columns of composite PK indexes. Avoid redundant indexes on employee_supervisors.employee_id, product_suppliers.product_id and order_shippers.order_id unless a measured workload justifies one. The detailed list of installed and deferred candidates is in [Physical Design](physical-design.md#8-indexing-strategy).

Do not index every column by default. Evaluate representative queries using execution plans, statistics, buffer usage and index size; account for the write cost of added indexes. Unique indexes chosen for integrity cannot simply be dropped because a read benchmark does not use them.

### 11.1. HF-45 validation

The initial index inspection confirmed 23 indexes, with no duplicate standalone indexes for the three composite PK leading-column prefixes. The two reference-name indexes were subsequently rebuilt under the same names after a test showed that the default locale allowed the otherwise duplicate name CAFÉ alongside Café. The final ICU-based definition corrected the failure without changing the approved rule.

The HF-45 functional suite reported 14/14 tests passed in 281 ms. It verified distinct accent forms, duplicate rejection across case and surrounding ordinary spaces, accented case conversion and duplicate-producing updates. Negative tests confirmed SQLSTATE 23505 came from the intended index. All fixture rows were rolled back. Identity sequences may still advance during tests.

The HF-42, HF-43 and HF-44 functional regression results are pending at this review point. No query performance benchmark has been executed as part of HF-45. More complex or geographic indexes will be considered only when representative data and execution plans are available.

## 12. Implementation sequence and remaining technical work

These steps describe dependencies, not completed Jira tasks. The exact filenames and task assignments follow [Project Conventions](conventions.md) and the configured Jira backlog.

| Stage | Work | Depends on |
| --- | --- | --- |
| Environment and schema | Verify actual database name, PostgreSQL version, UTF-8, collation and time zone; confirm that deterministic ICU collation `pg_catalog."und-x-icu"` is available. The database already exists locally as hungry-foods; the target naming convention is hungry_foods. Establish erp without assuming a database rename. | HF-35 review |
| Reference and master tables | Implement countries/categories, then customers, employees, shippers, suppliers and products. | Schema |
| Transactional and association tables | Implement orders, order_details and the three association tables. | Referenced base tables |
| Declarative integrity | Reconcile PKs, identity properties, FKs, 14 baseline checks and three explicit integrity indexes with the design; avoid duplicate definitions. Install the two expression indexes and eight priority FK indexes in `sql/ddl/04_create_indexes.sql`; preserve the partial CEO index in the HF-43 hierarchy script. | Table definitions; FK definitions for the initial index stage |
| Business-rule enforcement | Implement controlled write operations, permission boundaries, final-state validation, concurrency-safe hierarchy and stock workflows. | Required tables and constraints |
| Sample data | Load controlled fictional reference/master/transaction data in valid atomic operations. | Applicable validation mechanisms |
| Integrity testing | Exercise accepted/rejected operations, input scale, minima, graph rules, rollback and concurrent transactions. | Complete enforcement of tested rules |
| Performance and queries | Build business queries and views, measure representative workload and add justified indexes. | Valid representative data |
| Documentation and final review | Record actual schema, execution order, tests, measured results and limitations. | Completed implementation stages |

The implementation tasks select and test the technical details of whitespace/case handling, February 29 age convention, decimal tie-rounding behavior, transaction isolation/lock ordering, controlled input API and permission model. HF-45 confirms the reference-name comparison for the tested ordinary-space and case variants; broader input-validation requirements remain separate. These are technical details, not unresolved demands for new entities or a change to the approved business policy.

## 13. HF-35 acceptance

- [x] Review the outstanding business-policy decisions.
- [x] Define the required logical and physical model refinements.
- [x] Record the implementation assumptions and validation boundaries.
- [x] Reassess normalization and reconcile dictionary, rules and requirements specifications.
- [x] Include the final corrected Draw.io files and image exports in the HF-35 branch.
- [x] Verify the repository documentation and diagram changes in the pull request; merge and move HF-35 to Done.

HF-35 recorded the design decisions. The subsequent implementation tasks provide DDL and transactional controls; HF-45 records index validation in Section 11.1. Regression and performance measurement remain separate from the HF-35 design acceptance.
