# Physical Database Design

**Project:** Hungry Foods — ERP Database  
**Epic:** Database Modeling  
**Task:** HF-33 — Design physical data model in Draw.io  
**Status:** Physical design specified — ready for final artifact and pull-request review  
**DBMS:** PostgreSQL  
**Target schema:** erp

## 1. Purpose and scope

This document translates the normalized logical model into a PostgreSQL-specific physical design. It records the column definitions, key-generation strategies, constraint inventory, referential actions, indexing candidates and implementation handoff. It accompanies the [editable physical model](diagrams/physical-data-model.drawio) and [image export](diagrams/physical-data-model.drawio.png).

The design follows the [Project Conventions](conventions.md), [Requirements](requirements.md), [Business Rules](business-rules.md), [Data Dictionary](data-dictionary.md) and [Normalization Review](normalization-review.md). All 12 tables and 68 attributes from the approved HF-32 target are preserved. NR-001 remains in effect: employment status is derived from termination_date, not stored separately.

This document is a specification, not executable DDL or evidence of a deployed schema. Business semantics that remain open are identified explicitly. The final database-model review must resolve decisions that affect implementation, or record a justified, bounded deferral before the affected code and tests are introduced.

## 2. Database architecture and design metrics

| Property | Design baseline |
| --- | --- |
| DBMS | PostgreSQL (record installed server version before implementation) |
| Database name | hungry_foods (target naming convention; existing local database may still be hungry-foods) |
| Schema | erp |
| Workload | OLTP |
| Character encoding | UTF-8 (target; verify in the actual database) |
| Identifier convention | Lowercase English snake_case; schema-qualified objects in SQL scripts |
| Relational design | 3NF under documented dependencies and scope assumptions |
| Tables | 12 |
| Columns | 68 |
| Mandatory / nullable columns | 49 / 19 |
| Primary keys | 12 (8 surrogate, 1 natural, 3 composite) |
| Alternate keys | 2 |
| Foreign keys | 16 |
| Identifying / non-identifying relationships | 6 / 10 |
| Identity columns | 8 |
| Explicit defaults (excluding identity generation) | 3 |
| Named baseline check conditions | 11 |
| Automatic B-tree indexes | 14 (12 PK, 2 UNIQUE) |
| Additional FK indexing candidates | 13 |

The name hungry_foods is a design target, not confirmation of a rename. Verify version, database name, encoding, collation and time zone before running deployment scripts.

## 3. PostgreSQL type and domain strategy

| Type | Columns | Rationale |
| --- | ---: | --- |
| INTEGER | 21 | Numeric identifiers, stock and quantities; adequate for the portfolio-scale workload. Reassess high-volume identifiers before approaching the integer range limit. |
| TEXT | 31 | Names, addresses, contacts, packaging, phone numbers and postal codes; no arbitrary length limits. |
| VARCHAR(3) | 6 | ISO 3166-1 alpha-3 country code and five matching foreign keys. |
| DATE | 5 | Calendar dates, without invented event timestamps. |
| NUMERIC(12,2) | 3 | Exact monetary storage for catalog price, historical line price and freight; ten integer digits and two fractional digits. |
| NUMERIC(5,2) | 1 | Percentage points, not fractions; 0.00 to 100.00 inclusive. |
| BOOLEAN | 1 | Product discontinuation flag. |
| **Total** | **68** | |

Design details:

- Textual phone numbers, extensions and postal codes preserve leading zeros, international formats and punctuation.
- Country codes use uppercase three-letter format. Length and character checks do not establish ISO membership; controlled reference loading must do so.
- Monetary values use exact decimals, not floating-point types. NUMERIC(12,2) has a maximum finite positive value of 9,999,999,999.99. Reject special NaN values in money checks; a positive-only predicate is insufficient in PostgreSQL. The bounded percentage check excludes NaN.
- The selected precision and scale are provisional for a common currency; currency identification, rounding stage, corrections and taxes are not finalized (OD-006). Do not aggregate mixed currencies.
- A positive whole stored INTEGER does not prove the original input was a whole number. Validate numeric quantities before type conversion in a controlled write interface; direct writes that bypass those validations must be restricted for operational use.
- A missing optional value is NULL, not zero, an empty string or a placeholder. Required text should reject blank or whitespace-only input; exact whitespace normalization and name comparison remain to be specified (OD-008).
- Default 0 for units_in_stock assumes newly registered inventory has not been received; FALSE for is_discontinued assumes a product starts in the regular catalog; default 0 for discount_percentage assumes no discount unless explicitly supplied. Freight cost has no default, because free freight is an explicit decision. No calendar date defaults are introduced, preserving explicit historical entry.

## 4. Physical column dictionary

The following inventory describes the current physical model. "None" means no explicit DEFAULT expression. Identity (ALWAYS) is an independent generation property, not a manually configured constant default. A nullable column may receive NULL when omitted. PK/FK/AK roles and descriptions remain traceable to the data dictionary. For composite PKs, the pair is unique; neither component is unique individually.

### 4.1. `countries`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `country_code` | `VARCHAR(3)` | No | None | PK | Yes |
| `country_name` | `TEXT` | No | None | AK | Yes |

### 4.2. `categories`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `category_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `category_name` | `TEXT` | No | None | AK | Yes |
| `description` | `TEXT` | Yes | None | — | No |

### 4.3. `customers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `customer_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `customer_name` | `TEXT` | No | None | — | No |
| `contact_name` | `TEXT` | Yes | None | — | No |
| `contact_title` | `TEXT` | Yes | None | — | No |
| `phone` | `TEXT` | No | None | — | No |
| `address` | `TEXT` | Yes | None | — | No |
| `city` | `TEXT` | Yes | None | — | No |
| `region` | `TEXT` | Yes | None | — | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `postal_code` | `TEXT` | Yes | None | — | No |

### 4.4. `employees`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `employee_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `first_name` | `TEXT` | No | None | — | No |
| `last_name` | `TEXT` | No | None | — | No |
| `job_title` | `TEXT` | No | None | — | No |
| `birth_date` | `DATE` | No | None | — | No |
| `hire_date` | `DATE` | No | None | — | No |
| `termination_date` | `DATE` | Yes | None | — | No |
| `address` | `TEXT` | Yes | None | — | No |
| `city` | `TEXT` | Yes | None | — | No |
| `region` | `TEXT` | Yes | None | — | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `postal_code` | `TEXT` | Yes | None | — | No |
| `phone` | `TEXT` | Yes | None | — | No |
| `phone_extension` | `TEXT` | Yes | None | — | No |

### 4.5. `shippers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `shipper_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `shipper_name` | `TEXT` | No | None | — | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `phone` | `TEXT` | Yes | None | — | No |

### 4.6. `suppliers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `supplier_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `supplier_name` | `TEXT` | No | None | — | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `phone` | `TEXT` | Yes | None | — | No |

### 4.7. `products`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `product_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `product_name` | `TEXT` | No | None | — | No |
| `category_id` | `INTEGER` | No | None | FK | No |
| `unit_price` | `NUMERIC(12,2)` | No | None | — | No |
| `units_in_stock` | `INTEGER` | No | `0` | — | No |
| `quantity_per_unit` | `TEXT` | Yes | None | — | No |
| `is_discontinued` | `BOOLEAN` | No | `FALSE` | — | No |

### 4.8. `orders`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `order_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `customer_id` | `INTEGER` | No | None | FK | No |
| `employee_id` | `INTEGER` | No | None | FK | No |
| `order_date` | `DATE` | No | None | — | No |
| `ship_date` | `DATE` | Yes | None | — | No |
| `freight_cost` | `NUMERIC(12,2)` | No | None | — | No |
| `delivery_recipient` | `TEXT` | No | None | — | No |
| `delivery_address` | `TEXT` | No | None | — | No |
| `delivery_country_code` | `VARCHAR(3)` | No | None | FK | No |
| `delivery_city` | `TEXT` | No | None | — | No |
| `delivery_region` | `TEXT` | Yes | None | — | No |
| `delivery_postal_code` | `TEXT` | No | None | — | No |

### 4.9. `order_details`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `order_detail_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `order_id` | `INTEGER` | No | None | FK | No |
| `product_id` | `INTEGER` | No | None | FK | No |
| `unit_price` | `NUMERIC(12,2)` | No | None | — | No |
| `discount_percentage` | `NUMERIC(5,2)` | No | `0` | — | No |
| `quantity` | `INTEGER` | No | None | — | No |

### 4.10. `employee_supervisors`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `employee_id` | `INTEGER` | No | None | PK, FK | No |
| `supervisor_id` | `INTEGER` | No | None | PK, FK | No |

### 4.11. `product_suppliers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `product_id` | `INTEGER` | No | None | PK, FK | No |
| `supplier_id` | `INTEGER` | No | None | PK, FK | No |

### 4.12. `order_shippers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `order_id` | `INTEGER` | No | None | PK, FK | No |
| `shipper_id` | `INTEGER` | No | None | PK, FK | No |

## 5. Primary and alternate keys; identity generation

### 5.1. Primary key constraints

| Constraint | Table | Ordered key columns | Strategy |
| --- | --- | --- | --- |
| pk_countries | countries | country_code | Natural, supplied from reference catalog |
| pk_categories | categories | category_id | INTEGER identity (ALWAYS) |
| pk_customers | customers | customer_id | INTEGER identity (ALWAYS) |
| pk_employees | employees | employee_id | INTEGER identity (ALWAYS) |
| pk_shippers | shippers | shipper_id | INTEGER identity (ALWAYS) |
| pk_suppliers | suppliers | supplier_id | INTEGER identity (ALWAYS) |
| pk_products | products | product_id | INTEGER identity (ALWAYS) |
| pk_orders | orders | order_id | INTEGER identity (ALWAYS) |
| pk_order_details | order_details | order_detail_id | INTEGER identity (ALWAYS) |
| pk_employee_supervisors | employee_supervisors | employee_id, supervisor_id | Composite, use referenced IDs |
| pk_product_suppliers | product_suppliers | product_id, supplier_id | Composite, use referenced IDs |
| pk_order_shippers | order_shippers | order_id, shipper_id | Composite, use referenced IDs |

Each of the eight surrogate IDs uses INTEGER GENERATED ALWAYS AS IDENTITY, backed by its own sequence, with starting value 1 and increment 1 under the conventional configuration. The primary key provides the actual uniqueness guarantee. Sequence gaps are normal following rollbacks or failed inserts; identifiers are not gapless document numbers. Explicit ID insertion is not a routine operation; exceptional migrations require controlled override and sequence synchronization. No identity is assigned to any FK component or to the country natural key.

### 5.2. Alternate keys

| Constraint | Table | Column | Basis |
| --- | --- | --- | --- |
| uq_countries_name | countries | country_name | BR-060 |
| uq_categories_name | categories | category_name | BR-061 |

Both are required and individually unique. Baseline uses ordinary UNIQUE constraints; case, accent and normalization semantics depend on the explicitly chosen collation/comparison policy and must be resolved under OD-008 before implementation. Neither customer/product names nor phone numbers are unique. Order-product pairs in order_details must not be unique (BR-024).

## 6. Foreign keys and referential actions

All FK columns are mandatory and use the same data type as the referenced key. Parent-side minimum child counts are business rules, not automatically enforced by a foreign key. The two CASCADE actions apply only to the order's dependent components once order deletion is permitted. All other relationships use RESTRICT for deletion. ON UPDATE RESTRICT is used for all referenced keys.

| Constraint | Child column | Parent column | ON DELETE | ON UPDATE | Rule / basis |
| --- | --- | --- | --- | --- | --- |
| fk_customers_countries | customers.country_code | countries.country_code | RESTRICT | RESTRICT | BR-004 |
| fk_employees_countries | employees.country_code | countries.country_code | RESTRICT | RESTRICT | BR-049 |
| fk_shippers_countries | shippers.country_code | countries.country_code | RESTRICT | RESTRICT | BR-050 |
| fk_suppliers_countries | suppliers.country_code | countries.country_code | RESTRICT | RESTRICT | BR-059 |
| fk_products_categories | products.category_id | categories.category_id | RESTRICT | RESTRICT | BR-013–014, BR-055 |
| fk_orders_customers | orders.customer_id | customers.customer_id | RESTRICT | RESTRICT | BR-002, BR-053 |
| fk_orders_employees | orders.employee_id | employees.employee_id | RESTRICT | RESTRICT | BR-008, BR-054 |
| fk_orders_countries | orders.delivery_country_code | countries.country_code | RESTRICT | RESTRICT | BR-038, BR-047 |
| fk_order_details_orders | order_details.order_id | orders.order_id | CASCADE | RESTRICT | BR-025, BR-057 |
| fk_order_details_products | order_details.product_id | products.product_id | RESTRICT | RESTRICT | BR-025, BR-052 |
| fk_employee_supervisors_employee | employee_supervisors.employee_id | employees.employee_id | RESTRICT | RESTRICT | BR-009–010 |
| fk_employee_supervisors_supervisor | employee_supervisors.supervisor_id | employees.employee_id | RESTRICT | RESTRICT | BR-009–010 |
| fk_product_suppliers_products | product_suppliers.product_id | products.product_id | RESTRICT | RESTRICT | BR-015 |
| fk_product_suppliers_suppliers | product_suppliers.supplier_id | suppliers.supplier_id | RESTRICT | RESTRICT | BR-015–016 |
| fk_order_shippers_orders | order_shippers.order_id | orders.order_id | CASCADE | RESTRICT | BR-041–042, BR-058 |
| fk_order_shippers_shippers | order_shippers.shipper_id | shippers.shipper_id | RESTRICT | RESTRICT | BR-040–042 |

The six identifying relationships are the two FKs in each associative table; the other ten are non-identifying. Cardinality and optionality remain as specified in the data dictionary. The business policy for employee supervision narrows the optional-many diagram multiplicity conditionally.

Referential action summary: 14 RESTRICT and 2 CASCADE on deletion; 16 RESTRICT on update. No SET NULL, SET DEFAULT or NO ACTION action is selected. RESTRICT blocks deletion or key changes when dependents exist; it does not by itself make unreferenced IDs immutable, or prevent deletion of unreferenced protected records. Stable keys and protected record lifecycle require controlled operations or permissions/validation. Changing a country code requires a controlled reference-data migration, not arbitrary cascading updates.

## 7. Integrity constraints

### 7.1. Declarative baseline

The 49 required columns are non-null (including PK components); 19 columns are nullable. PKs and alternate keys enforce their specified uniqueness. The following 11 named checks are the baseline specific conditions represented in the Draw.io model, with technical refinements for non-finite dates and monetary values to review at implementation. These are conditions to implement and test, not executable SQL statements.

| Table | Constraint | Condition | Traceability |
| --- | --- | --- | --- |
| countries | chk_countries_code_format | Exactly three uppercase ASCII letters; approved ISO 3166-1 alpha-3 membership is maintained by reference-data population. | BR-060; OD-008 |
| employees | chk_employees_minimum_hire_age | Both birth and hire dates are finite calendar values; hire date is on or after the sixteenth birthday. | BR-011–012 |
| employees | chk_employees_termination_date | Termination date is absent or a finite date on or after hire date. | BR-054 |
| products | chk_products_unit_price | Finite unit price strictly greater than zero. | BR-018 |
| products | chk_products_units_in_stock | Stock is at least zero. | BR-019 |
| orders | chk_orders_freight_cost | Finite freight cost at least zero. | BR-043–044 |
| orders | chk_orders_ship_date | Order date is finite; ship date is absent or a finite date on or after order date. | BR-045–046 |
| order_details | chk_order_details_unit_price | Finite transaction unit price strictly greater than zero. | BR-033; OD-006 |
| order_details | chk_order_details_discount | Discount is between 0.00 and 100.00 inclusive. | BR-028–031 |
| order_details | chk_order_details_quantity | Stored whole-unit quantity is strictly positive. | BR-027 |
| employee_supervisors | chk_employee_supervisors_self_reference | employee_id differs from supervisor_id. | BR-010 |

Implementation notes:

- A CHECK expression that evaluates to unknown due to NULL can pass; required columns also need NOT NULL semantics. Optional termination and ship dates intentionally permit NULL.
- Calendar comparisons must use a precise age-at-hire calculation, not a current-age calculation or a year-number difference. Define and test the February 29 anniversary edge case; no future departure may be written under the effective-termination policy.
- Range checks must reject non-finite monetary values and cover numeric-scale coercion. Admission rules for more than two decimal places must be specified before writes.
- Additional nonblank-text checks are a proposed data-quality policy, not included in the 11 specific conditions. Confirm representation and comparison of text, phone and postal values before implementation. Do not mistake a length limit or NOT NULL for complete data-quality validation.
- Row-local checks must not read stock, unrelated rows or other tables. They do not guarantee cross-row invariants.

### 7.2. Cross-row and transactional enforcement

| Requirement | BR | Proposed enforcement / remaining design |
| --- | --- | --- |
| Category has at least one product | BR-014 | Validate final state of atomic creation, reclassification and deletion. |
| Product has at least one supplier; supplier has at least one product | BR-015–016 | Validate both sides at operation completion; lock affected parent records and coordinate concurrent changes. |
| Order has at least one line and one carrier | BR-023, BR-035, BR-041 | Insert order, lines and assignments in one transaction; deferred validation at commit. Reject removal of last required dependent unless the parent is validly removed in the same operation. |
| No self-supervision | BR-010 | Row-local check; composite PK rejects duplicate direct edges. |
| No circular reporting | BR-010 | Recursive reachability validation on edge insertion/update; serialize or otherwise coordinate concurrent hierarchy modifications. |
| CEO has no supervisor; other active employees have at least one | BR-010 | Deferred validation covering employee and association changes; explicitly identify CEO and resolve succession/inactive-supervisor semantics (OD-007, OD-009). |
| Stock availability and concurrent allocation | BR-034, BR-036 | Aggregate order quantity by product, including repeated lines; lock affected product rows in consistent order, validate and apply stock accounting in a single transaction. Reservation/deduction/release policy pending (OD-005). |
| Reject fractional quantities | BR-027 | Pre-conversion validation of raw numeric/text input; restrict bypass of controlled write operations. |
| Preserve employees after departure | BR-054 | Controlled termination update and deletion guard, including unreferenced employees. Write-time validation rejects future effective dates. |
| Reject dispatched-order deletion | BR-056 | Validate eligibility before parent delete/cascade; prevent lifecycle bypass through unauthorized changes to dispatch status or direct dependent deletion. |
| Delete components of eligible order | BR-057–058 | Cascade only after business eligibility checks; any stock release is part of the same atomic transaction under the future inventory policy. |
| Preserve transaction price and delivery snapshot | BR-032, BR-039, BR-051 | No master-data copying on later changes; authorized historical correction policy remains open. |

Deferred constraint triggers are candidates for rules requiring a valid committed state, combined with controlled database operations, permissions and concurrency-safe locking/isolation. The design must cover INSERT, UPDATE and DELETE on both parent and child tables as applicable. A simple row trigger that counts children, or a validation query without concurrency controls, is not sufficient to guarantee these invariants. Exact implementation and tests are not yet selected for every operation.

## 8. Indexing strategy

The default access method is B-tree. The 12 PK and 2 UNIQUE constraints supply 14 automatic indexes. PostgreSQL does not automatically index referencing FK columns. Three FK search prefixes are already served by composite PK indexes: employee_supervisors.employee_id, product_suppliers.product_id and order_shippers.order_id. They do not require duplicate leading-column indexes by default.

### 8.1. Foreign-key candidates

| Priority | Table | Column | Candidate name | Expected use |
| --- | --- | --- | --- | --- |
| Priority | products | category_id | idx_products_category_id | Category filtering and FK lookups |
| Priority | orders | customer_id | idx_orders_customer_id | Customer order history and FK lookups |
| Priority | orders | employee_id | idx_orders_employee_id | Employee sales and FK lookups |
| Priority | order_details | order_id | idx_order_details_order_id | Order-line retrieval and cascading deletion |
| Priority | order_details | product_id | idx_order_details_product_id | Product sales and FK lookups |
| Priority | employee_supervisors | supervisor_id | idx_employee_supervisors_supervisor_id | Reverse hierarchy traversal |
| Priority | product_suppliers | supplier_id | idx_product_suppliers_supplier_id | Reverse supplier-to-product lookup |
| Priority | order_shippers | shipper_id | idx_order_shippers_shipper_id | Reverse carrier-to-order lookup |
| Geographic | customers | country_code | idx_customers_country_code | Country-based search and FK checks |
| Geographic | employees | country_code | idx_employees_country_code | Country-based search and FK checks |
| Geographic | shippers | country_code | idx_shippers_country_code | Country-based search and FK checks |
| Geographic | suppliers | country_code | idx_suppliers_country_code | Country-based search and FK checks |
| Geographic | orders | delivery_country_code | idx_orders_delivery_country_code | Destination filters and FK checks |

These 13 candidates are nonunique. Eight support core ERP joins and reverse associations; five geographic candidates require particular attention to cardinality/distribution and actual demand.

### 8.2. Conditional business-query candidates

| Candidate | Ordered columns | Use |
| --- | --- | --- |
| idx_orders_order_date | orders (order_date) | Period filtering |
| idx_orders_customer_date | orders (customer_id, order_date) | Customer history by period |
| idx_orders_employee_date | orders (employee_id, order_date) | Employee sales by period |
| idx_order_details_order_product | order_details (order_id, product_id) | Aggregate repeated product lines |
| idx_products_product_name | products (product_name) | Exact-name search |

None of these is automatically an implementation requirement. A suitable composite index may supersede a similar single-column candidate. In particular, order-product indexing is not a unique restriction. Avoid indiscriminate indexing of low-selectivity flags. Assess the write overhead on the OLTP workload.

Later performance work must populate representative data, collect statistics, compare EXPLAIN and EXPLAIN (ANALYZE, BUFFERS) plans for representative read queries, and evaluate execution time, estimated/actual rows, scan methods, buffer usage, index size and write cost. EXPLAIN ANALYZE executes the statement; exercise care with write statements. Retain only justified indexes; document decisions and keep unique/PK indexes necessary for integrity.

## 9. Outstanding decisions and review gates

| ID | Status after HF-33 | Resolution or remaining work |
| --- | --- | --- |
| OD-001 | Resolved policy | No CEO supervisor; active non-CEO employees require supervision; no self-reference or cycles. Implementation depends on OD-007/009. |
| OD-002 | Resolved policy | Positive whole-unit order quantities; prevent coercion bypass. |
| OD-003 | Strategy specified; operational semantics open | Atomic final-state validation selected as candidate. Confirm creation/removal/reclassification and locking for mandatory participation. |
| OD-004 | Structural baseline adopted | One order-level dispatch date and freight total, multiple carrier assignments. Confirm full-dispatch semantics; partial shipment requirement would trigger model revision. |
| OD-005 | Open | Define reservation or deduction event, edits, cancellation, release and concurrent transaction protocol before stock-changing operations. |
| OD-006 | Physical representation specified; business semantics open | Positive finite transaction price; inclusive percentage 0–100, two decimal places; zero net amount via full discount. Confirm currency, rounding/input-scale handling and historical correction policy. |
| OD-007 | Partially resolved | Effective termination only; RESTRICT/CASCADE baseline. Confirm employee transfer/rehire, CEO succession with OD-009, assignment eligibility, deletion/cancellation, retention and stock rollback. |
| OD-008 | Partially resolved | ISO alpha-3, TEXT for packaging/phone/postcodes, required/nullable baseline. Confirm text comparison/normalization, geographic catalog, international delivery postal-code optionality, date edge cases and validity. |
| OD-009 | Open | Identify CEO unambiguously (free-text job_title is not a reliable sole identifier); define uniqueness, succession and initialization. Confirm whether a model refinement is needed. |

A design-level document and diagram may be reviewed before these operational decisions are resolved. However, the final database-model review must identify which decisions block DDL or which can safely be deferred to a specified implementation/test task. No rule may be marked enforced solely because it is documented.

## 10. Implementation handoff

Follow conventions.md and define the exact dependency/execution order. Expected sequence (not yet implemented):

1. Verify PostgreSQL environment and create the erp schema through a version-controlled script.
2. Define parent/reference tables, then master data, orders, order details and associations. Establish PKs, identity generation, local checks and mandatory properties.
3. Create named foreign keys and any remaining constraints without duplicate definitions; implement agreed operational validation, transactional routines and permissions in appropriate version-controlled scripts.
4. Load controlled synthetic reference, master and transactional data in a way that respects mandatory relationships and atomic business operations.
5. Test positive, negative and concurrent cases before performance tuning. Add selected indexes based on representative workload analysis.
6. Document setup, execution order, results and known limitations.

Planned filenames and directories follow conventions.md; these scripts are not part of HF-33. A graph with mandatory associations may require loading related entities in the same transaction even though table creation follows dependency order.

## 11. Review and validation scenarios

| Scenario | Expected outcome (planned, unexecuted) |
| --- | --- |
| New category/customer/employee/order without explicit ID | Identity generated when the remainder of the business operation is valid. |
| Duplicate country or category name under the selected comparison policy | Reject. |
| Invalid alpha-3 format or missing country reference | Reject. |
| Customer with shared phone; missing required phone | Shared phone allowed; missing required phone rejected. Blank-text behavior follows agreed validation. |
| Hire before sixteenth birthday; hire on sixteenth birthday | Reject; accept respectively, subject to other constraints. |
| Future termination or termination before hiring | Reject. |
| Stock defaults to zero; discontinued flag defaults to FALSE | Accept valid product registration with required category and supplier association. |
| Zero or NaN catalog/transaction price; negative or NaN freight | Reject. |
| Zero freight, 0% or 100% discount | Accept with a valid positive quantity and positive price. |
| Discount outside [0, 100]; zero/negative/fractional quantity | Reject under the complete input-validation strategy. |
| Two repeated product lines in one order | Accept only if total requested stock is available and other rules are met. |
| Two concurrent orders competing for insufficient stock | No over-allocation; reject or retry one operation according to agreed policy. |
| Self-assignment or cycle in employee hierarchy | Reject; test concurrent graph mutations as well. |
| Duplicate association pair | Reject. |
| Commit an order without items or carriers, category without products, product without suppliers or supplier without products | Reject. |
| Dispatch precedes order creation | Reject. |
| Delete referenced customer, employee history, category, product or carrier | Reject as applicable to lifecycle and referential rules. |
| Delete eligible undispatched order | Remove its lines and carrier associations atomically; release stock as defined by policy. |
| Delete dispatched order | Reject before cascade. |
| Change catalog price or customer registration address | Historical order lines/delivery values remain unchanged. |
| Update a referenced identifier | Reject according to FK update policy. |

## 12. Diagram representation and acceptance

The physical diagram retains the logical model's four color classifications: gray (Reference Data), blue (Master Data), green (Transactional Data) and red (Associative Entities). Attribute notation is PK/FK/AK for key roles, NN for NOT NULL, NULL for nullable, AI for GENERATED ALWAYS AS IDENTITY, DF for explicit DEFAULT and CHK for check conditions. Solid lines identify relationships contributing to the child PK; dashed lines represent non-identifying relationships. The accompanying notes summarize referential actions, indexing candidates and advanced business rules. Detailed constraint names and enforcement strategies are maintained in this document rather than crowding the diagram.

The reviewed diagram revision contained 12 tables, 68 columns, eight identity columns, three defaults and 16 relationship connectors (six identifying and ten non-identifying). Its final connector correction was reported complete by the project author: employees.country_code must link to countries.country_code, not employees.postal_code. Recheck the corrected editable file and the exported PNG in the PR. Use an opaque, high-contrast PNG export and confirm labels and connectors are readable.

### 12.1. HF-33 acceptance checklist

- [x] Define database and schema specifications.
- [x] Specify types, nullability and default/identity properties for all 68 attributes.
- [x] Specify primary, foreign, alternate and composite keys.
- [x] Specify 11 baseline check conditions and identify additional cross-row rules.
- [x] Specify all 16 referential actions.
- [x] Inventory 14 automatic indexes and 13 FK indexing candidates.
- [x] Prepare physical design documentation and decision register handoff.
- [ ] Review corrected final Draw.io file and PNG export against this specification (including employees.country_code → countries.country_code).
- [ ] Reconcile documentation and diagram in the HF-33 branch.
- [ ] Review and merge the pull request; link it in Jira and move HF-33 to Done.

No SQL has been executed or validated as part of this design task. The next milestone is final database model review, before application schema implementation.

## 13. PostgreSQL reference documentation

- [Data Types](https://www.postgresql.org/docs/current/datatype.html)
- [Numeric Types](https://www.postgresql.org/docs/current/datatype-numeric.html)
- [Identity Columns](https://www.postgresql.org/docs/current/ddl-identity-columns.html)
- [Constraints](https://www.postgresql.org/docs/current/ddl-constraints.html)
- [Indexes](https://www.postgresql.org/docs/current/indexes.html)
- [Multicolumn Indexes](https://www.postgresql.org/docs/current/indexes-multicolumn.html)

