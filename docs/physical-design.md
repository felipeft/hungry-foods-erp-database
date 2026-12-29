# Physical Database Design

**Project:** Hungry Foods - ERP Database  
**Project stage:** Database Implementation  
**Origin:** HF-33 physical design; revised during HF-35 and HF-45  
**Status:** Initial indexes installed and functionally validated in HF-45; regression and performance validation pending  
**DBMS:** PostgreSQL  
**Target schema:** erp

## 1. Purpose and scope

This document translates the normalized logical model into a PostgreSQL-specific physical design. It records the column definitions, key-generation strategies, constraint inventory, referential actions, indexing candidates and implementation handoff. It accompanies the [editable physical model](diagrams/physical-data-model.drawio) and [image export](diagrams/physical-data-model.drawio.png).

The design follows the [Project Conventions](conventions.md), [Requirements](requirements.md), [Business Rules](business-rules.md), [Data Dictionary](data-dictionary.md) and [Normalization Review](normalization-review.md). The 12 relations from HF-32 are preserved. HF-35 extends the 68-attribute baseline to 70 columns by adding is_ceo and cancel_date, and makes delivery_postal_code nullable. NR-001 remains in effect: employment status is derived from termination_date, not stored separately.

This document is a physical design specification. Section 8 also records the observed HF-45 index implementation and functional test results; the remaining design specifications are not, by themselves, deployment evidence. The business policies are specified in [Implementation Decisions](implementation-decisions.md). Exact implementation mechanisms and validation work are identified separately from approved business behavior.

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
| Columns | 70 |
| Mandatory / nullable columns | 49 / 21 |
| Primary keys | 12 (8 surrogate, 1 natural, 3 composite) |
| Alternate keys | 2 |
| Foreign keys | 16 |
| Identifying / non-identifying relationships | 6 / 10 |
| Identity columns | 8 |
| Explicit defaults (excluding identity generation) | 4 |
| Named baseline check conditions | 14 |
| Automatic B-tree indexes | 12 (PK) |
| Explicit unique expression indexes | 2 |
| Explicit partial unique indexes | 1 |
| Additional FK indexing candidates | 13 (8 installed in HF-45, 5 deferred) |
| Initial index inventory, observed in HF-45 | 23 (12 PK, 2 unique expression, 1 partial unique, 8 nonunique FK) |

The name hungry_foods is a design target, not confirmation of a rename. Verify version, database name, encoding, collation and time zone before running deployment scripts. HF-45 requires a PostgreSQL installation providing the deterministic ICU collation `pg_catalog."und-x-icu"`.

## 3. PostgreSQL type and domain strategy

| Type | Columns | Rationale |
| --- | ---: | --- |
| INTEGER | 21 | Numeric identifiers, stock and quantities; adequate for the portfolio-scale workload. Reassess high-volume identifiers before approaching the integer range limit. |
| TEXT | 31 | Names, addresses, contacts, packaging, phone numbers and postal codes; no arbitrary length limits. |
| VARCHAR(3) | 6 | ISO 3166-1 alpha-3 country code and five matching foreign keys. |
| DATE | 6 | Calendar dates, without invented event timestamps. |
| NUMERIC(12,2) | 3 | Exact monetary storage for catalog price, historical line price and freight; ten integer digits and two fractional digits. |
| NUMERIC(5,2) | 1 | Percentage points, not fractions; 0.00 to 100.00 inclusive. |
| BOOLEAN | 2 | Current CEO role and product discontinuation flags. |
| **Total** | **70** | |

Design details:

- Textual phone numbers, extensions and postal codes preserve leading zeros, international formats and punctuation.
- Country codes use uppercase three-letter format. Length and character checks do not establish ISO membership; controlled reference loading must do so.
- Monetary values use exact decimals, not floating-point types. NUMERIC(12,2) has a maximum finite positive value of 9,999,999,999.99. Reject special NaN values in money checks; a positive-only predicate is insufficient in PostgreSQL. The bounded percentage check excludes NaN.
- All money is in BRL. Derive net line amounts rounded to two decimals before summing them and adding freight once. Do not silently round input to the column scale: reject unrepresentable values before conversion. Taxes, exchange rates and multicurrency transactions are out of scope (OD-006).
- A positive whole stored INTEGER does not prove the original input was a whole number. Validate numeric quantities before type conversion in a controlled write interface; direct writes that bypass those validations must be restricted for operational use.
- A missing optional value is NULL, not zero, an empty string or a placeholder. Required text must reject blank or whitespace-only input. Country and category name uniqueness uses a trimmed, case-normalized comparison; accents are not treated as equivalent by policy (OD-008). Missing delivery postal code is allowed.
- Default 0 for units_in_stock assumes newly registered inventory has not been received; FALSE for is_discontinued assumes a product starts in the regular catalog; default 0 for discount_percentage assumes no discount unless explicitly supplied. Default FALSE for is_ceo identifies an ordinary employee unless explicitly assigned the CEO role. Freight cost has no default, because free freight is an explicit decision. No calendar date defaults are introduced, preserving explicit historical entry.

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
| `description` | `TEXT` | Yes | None | - | No |

### 4.3. `customers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `customer_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `customer_name` | `TEXT` | No | None | - | No |
| `contact_name` | `TEXT` | Yes | None | - | No |
| `contact_title` | `TEXT` | Yes | None | - | No |
| `phone` | `TEXT` | No | None | - | No |
| `address` | `TEXT` | Yes | None | - | No |
| `city` | `TEXT` | Yes | None | - | No |
| `region` | `TEXT` | Yes | None | - | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `postal_code` | `TEXT` | Yes | None | - | No |

### 4.4. `employees`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `employee_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `first_name` | `TEXT` | No | None | - | No |
| `last_name` | `TEXT` | No | None | - | No |
| `job_title` | `TEXT` | No | None | - | No |
| `is_ceo` | `BOOLEAN` | No | `FALSE` | - | No |
| `birth_date` | `DATE` | No | None | - | No |
| `hire_date` | `DATE` | No | None | - | No |
| `termination_date` | `DATE` | Yes | None | - | No |
| `address` | `TEXT` | Yes | None | - | No |
| `city` | `TEXT` | Yes | None | - | No |
| `region` | `TEXT` | Yes | None | - | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `postal_code` | `TEXT` | Yes | None | - | No |
| `phone` | `TEXT` | Yes | None | - | No |
| `phone_extension` | `TEXT` | Yes | None | - | No |

### 4.5. `shippers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `shipper_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `shipper_name` | `TEXT` | No | None | - | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `phone` | `TEXT` | Yes | None | - | No |

### 4.6. `suppliers`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `supplier_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `supplier_name` | `TEXT` | No | None | - | No |
| `country_code` | `VARCHAR(3)` | No | None | FK | No |
| `phone` | `TEXT` | Yes | None | - | No |

### 4.7. `products`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `product_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `product_name` | `TEXT` | No | None | - | No |
| `category_id` | `INTEGER` | No | None | FK | No |
| `unit_price` | `NUMERIC(12,2)` | No | None | - | No |
| `units_in_stock` | `INTEGER` | No | `0` | - | No |
| `quantity_per_unit` | `TEXT` | Yes | None | - | No |
| `is_discontinued` | `BOOLEAN` | No | `FALSE` | - | No |

### 4.8. `orders`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `order_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `customer_id` | `INTEGER` | No | None | FK | No |
| `employee_id` | `INTEGER` | No | None | FK | No |
| `order_date` | `DATE` | No | None | - | No |
| `ship_date` | `DATE` | Yes | None | - | No |
| `cancel_date` | `DATE` | Yes | None | - | No |
| `freight_cost` | `NUMERIC(12,2)` | No | None | - | No |
| `delivery_recipient` | `TEXT` | No | None | - | No |
| `delivery_address` | `TEXT` | No | None | - | No |
| `delivery_country_code` | `VARCHAR(3)` | No | None | FK | No |
| `delivery_city` | `TEXT` | No | None | - | No |
| `delivery_region` | `TEXT` | Yes | None | - | No |
| `delivery_postal_code` | `TEXT` | Yes | None | - | No |

### 4.9. `order_details`

| Column | PostgreSQL type | Nullable | Default / generation | Key | Individually unique |
| --- | --- | :---: | --- | --- | :---: |
| `order_detail_id` | `INTEGER` | No | Identity (ALWAYS) | PK | Yes |
| `order_id` | `INTEGER` | No | None | FK | No |
| `product_id` | `INTEGER` | No | None | FK | No |
| `unit_price` | `NUMERIC(12,2)` | No | None | - | No |
| `discount_percentage` | `NUMERIC(5,2)` | No | `0` | - | No |
| `quantity` | `INTEGER` | No | None | - | No |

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

| Unique expression index | Table | Logical key | Comparison | Basis |
| --- | --- | --- | --- | --- |
| uq_countries_name | countries | country_name | Lowercase trimmed name | BR-060 |
| uq_categories_name | categories | category_name | Lowercase trimmed name | BR-061 |

Both columns are mandatory and logically unique. The physical implementation uses explicit unique expression indexes over the lowercase, trimmed name, rather than separate ordinary UNIQUE constraints. This preserves the two alternate keys under the agreed comparison policy. HF-45 explicitly applies the deterministic ICU collation `pg_catalog."und-x-icu"` inside LOWER, so case conversion does not depend on the database default locale. Accent distinctions remain significant. The expressions are:

- `uq_countries_name`: `LOWER(BTRIM(country_name) COLLATE pg_catalog."und-x-icu")`
- `uq_categories_name`: `LOWER(BTRIM(category_name) COLLATE pg_catalog."und-x-icu")`

The first HF-45 run accepted an accented uppercase duplicate (Café / CAFÉ). Rebuilding both indexes with the explicit collation corrected the failure, and all 14 functional tests passed. The source text remains unchanged. BTRIM handles ordinary surrounding spaces; nonblank validation, other whitespace and Unicode canonical equivalence are separate input-quality concerns. For the current model, no FK references these alternate keys.

Neither customer/product names nor phone numbers are unique. Order-product pairs in order_details must not be unique (BR-024).

### 5.3. CEO role uniqueness

| Partial unique index | Table | Indexed column | Predicate | Basis |
| --- | --- | --- | --- | --- |
| uq_employees_single_ceo | employees | is_ceo | Only rows where is_ceo is TRUE | BR-010, BR-062, BR-068 |

The partial index was installed during HF-43 and preserved in HF-45. It permits many FALSE rows but at most one TRUE row. A local check requires that the CEO have no effective termination date. An independent final-state validation is necessary to require exactly one CEO whenever active employees exist. During succession, clear the former CEO flag before setting the replacement flag inside the same transaction. The partial index is not an alternate candidate key for employees.

## 6. Foreign keys and referential actions

All FK columns are mandatory and use the same data type as the referenced key. Parent-side minimum child counts are business rules, not automatically enforced by a foreign key. The two CASCADE actions apply only to the order's dependent components once order deletion is permitted. All other relationships use RESTRICT for deletion. ON UPDATE RESTRICT is used for all referenced keys.

| Constraint | Child column | Parent column | ON DELETE | ON UPDATE | Rule / basis |
| --- | --- | --- | --- | --- | --- |
| fk_customers_countries | customers.country_code | countries.country_code | RESTRICT | RESTRICT | BR-004 |
| fk_employees_countries | employees.country_code | countries.country_code | RESTRICT | RESTRICT | BR-049 |
| fk_shippers_countries | shippers.country_code | countries.country_code | RESTRICT | RESTRICT | BR-050 |
| fk_suppliers_countries | suppliers.country_code | countries.country_code | RESTRICT | RESTRICT | BR-059 |
| fk_products_categories | products.category_id | categories.category_id | RESTRICT | RESTRICT | BR-013-014, BR-055 |
| fk_orders_customers | orders.customer_id | customers.customer_id | RESTRICT | RESTRICT | BR-002, BR-053 |
| fk_orders_employees | orders.employee_id | employees.employee_id | RESTRICT | RESTRICT | BR-008, BR-054 |
| fk_orders_countries | orders.delivery_country_code | countries.country_code | RESTRICT | RESTRICT | BR-038, BR-047 |
| fk_order_details_orders | order_details.order_id | orders.order_id | CASCADE | RESTRICT | BR-025, BR-057 |
| fk_order_details_products | order_details.product_id | products.product_id | RESTRICT | RESTRICT | BR-025, BR-052 |
| fk_employee_supervisors_employee | employee_supervisors.employee_id | employees.employee_id | RESTRICT | RESTRICT | BR-009-010 |
| fk_employee_supervisors_supervisor | employee_supervisors.supervisor_id | employees.employee_id | RESTRICT | RESTRICT | BR-009-010 |
| fk_product_suppliers_products | product_suppliers.product_id | products.product_id | RESTRICT | RESTRICT | BR-015 |
| fk_product_suppliers_suppliers | product_suppliers.supplier_id | suppliers.supplier_id | RESTRICT | RESTRICT | BR-015-016 |
| fk_order_shippers_orders | order_shippers.order_id | orders.order_id | CASCADE | RESTRICT | BR-041-042, BR-058 |
| fk_order_shippers_shippers | order_shippers.shipper_id | shippers.shipper_id | RESTRICT | RESTRICT | BR-040-042 |

The six identifying relationships are the two FKs in each associative table; the other ten are non-identifying. Cardinality and optionality remain as specified in the data dictionary. The business policy for employee supervision narrows the optional-many diagram multiplicity conditionally.

Referential action summary: 14 RESTRICT and 2 CASCADE on deletion; 16 RESTRICT on update. No SET NULL, SET DEFAULT or NO ACTION action is selected. RESTRICT blocks deletion or key changes when dependents exist; it does not by itself make unreferenced IDs immutable, or prevent deletion of unreferenced protected records. Stable keys and protected record lifecycle require controlled operations or permissions/validation. Changing a country code requires a controlled reference-data migration, not arbitrary cascading updates.

## 7. Integrity constraints

### 7.1. Declarative baseline

The 49 required columns are non-null (including PK components); 21 columns are nullable. Primary key constraints and the specified unique indexes enforce uniqueness. The following 14 named checks are the baseline specific conditions represented in the Draw.io model, including finite date and numeric domains. These are conditions to implement and test, not executable SQL statements.

| Table | Constraint | Condition | Traceability |
| --- | --- | --- | --- |
| countries | chk_countries_code_format | Exactly three uppercase ASCII letters; approved ISO 3166-1 alpha-3 membership is maintained by reference-data population. | BR-060; OD-008 |
| employees | chk_employees_minimum_hire_age | Both birth and hire dates are finite calendar values; hire date is on or after the sixteenth birthday. | BR-011-012 |
| employees | chk_employees_termination_date | Termination date is absent or a finite date on or after hire date. | BR-054, BR-067 |
| employees | chk_employees_ceo_active | If is_ceo is true, termination_date must be absent. | BR-010, BR-062, BR-068 |
| products | chk_products_unit_price | Finite unit price strictly greater than zero. | BR-018 |
| products | chk_products_units_in_stock | Stock is at least zero. | BR-019 |
| orders | chk_orders_freight_cost | Finite freight cost at least zero. | BR-043-044 |
| orders | chk_orders_ship_date | Order date is finite; ship date is absent or a finite date on or after order date. | BR-045-046, BR-067 |
| orders | chk_orders_cancel_date | Cancel date is absent or a finite date on or after order date. | BR-067, BR-069 |
| orders | chk_orders_terminal_dates | Ship date and cancel date cannot both be present. | BR-069 |
| order_details | chk_order_details_unit_price | Finite transaction unit price strictly greater than zero. | BR-033; OD-006 |
| order_details | chk_order_details_discount | Discount is between 0.00 and 100.00 inclusive. | BR-028-031 |
| order_details | chk_order_details_quantity | Stored whole-unit quantity is strictly positive. | BR-027 |
| employee_supervisors | chk_employee_supervisors_self_reference | employee_id differs from supervisor_id. | BR-010 |

Implementation notes:

- A CHECK expression that evaluates to unknown due to NULL can pass; required columns also need NOT NULL semantics. Optional termination, ship and cancellation dates intentionally permit NULL.
- Calendar comparisons must use a precise age-at-hire calculation, not a current-age calculation or a year-number difference. Agree and test the February 29 anniversary convention before implementing the age check. Future effective dates must be rejected at the write boundary, using the verified business calendar; avoid time-dependent CHECK conditions for these admission rules.
- Range checks must reject non-finite monetary values. Reject loss of precision, excess significant decimal scale and fractional integer inputs before conversion in the controlled write interface; a CHECK on an already coerced value cannot detect the original input.
- Nonblank required text is an approved data-quality policy, not included in the 14 specific diagram conditions. Enforce it in the appropriate validation layer; normalize missing optional text to NULL. The 14 count does not include any supplementary checks to be introduced during implementation. Do not mistake a length limit or NOT NULL for complete data-quality validation.
- Row-local checks must not read stock, unrelated rows or other tables. They do not guarantee cross-row invariants.

### 7.2. Cross-row and transactional enforcement

| Requirement | BR | Enforcement design |
| --- | --- | --- |
| Category has at least one product | BR-014, BR-070 | Validate final state of atomic creation, reclassification and deletion. Coordinate concurrent removal or reassignment of required children. |
| Product has at least one supplier; supplier has at least one product | BR-015-016, BR-070 | Validate both sides at operation completion and lock affected parents. |
| Order has at least one line and carrier | BR-023, BR-035, BR-041, BR-070 | Insert order, lines and assignments atomically; validate minimum participation at commit. |
| No self-supervision or reporting cycles | BR-010 | Local check and composite key; recursive reachability validation for cycles, with coordinated concurrent graph changes. |
| Single CEO and active supervision | BR-010, BR-062, BR-068 | Partial unique index + active-role local check + final-state existence/participation validation. Require active endpoints; handle termination and succession atomically. |
| Inventory and pending-order edits | BR-034, BR-036 | Aggregate quantities by product; lock order and affected products consistently before validation. Apply stock deduction or net allocation difference within the transaction. |
| Cancellation or eligible deletion | BR-036, BR-056-058, BR-069 | Lock the pending order, validate eligibility, restore allocated stock exactly once and record cancellation or delete. Cascade only for eligible deletion. |
| Terminal-order history | BR-032, BR-039, BR-051, BR-056, BR-069 | Block edits, deletion and direct modification of terminal order lines/carrier assignments; dispatch only from pending, no further stock deduction. |
| Original input and effective dates | BR-064-067 | Controlled raw input validation prior to coercion; reject future effective dates, unrepresentable numeric values and blank required text. |
| Employment retention and assignment | BR-054, BR-068 | Termination update only; preserve employee records and historical orders. Require active employee for new assignments; remove obsolete reporting links and restore hierarchy in the same transaction. |

Deferred constraint triggers are candidates for final-state requirements, combined with controlled write operations and permissions. Use a concurrency-safe protocol covering parent and child INSERT, UPDATE and DELETE as applicable; counting children in a single trigger without coordinating concurrent changes is insufficient. Reject direct operational writes that bypass the chosen protocols. The exact routines, trigger design, lock ordering, isolation and integration tests are implementation work. See [Implementation Decisions](implementation-decisions.md).

## 8. Indexing strategy

The default access method is B-tree. The 12 primary key constraints supply 12 automatic indexes. The two unique expression indexes and the partial unique CEO index are explicitly created for integrity (15 required indexes in total, excluding any performance candidates). PostgreSQL does not automatically index referencing FK columns. Three FK search prefixes are already served by composite PK indexes: employee_supervisors.employee_id, product_suppliers.product_id and order_shippers.order_id. They do not require duplicate leading-column indexes by default.

### 8.1. Foreign-key index selection

| Priority | Table | Column | Index name | Expected use |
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

All 13 candidates are nonunique. HF-45 installed the eight rows marked Priority in `sql/ddl/04_create_indexes.sql`; the five Geographic rows remain deferred until representative data and query plans justify them. The three composite PK leading-column prefixes do not receive duplicate standalone indexes. The order-product pair remains nonunique.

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

### 8.3. HF-45 implementation and validation

The initial index inventory returned by `pg_indexes` in the erp schema contained 23 B-tree indexes:

| Index group | Observed count | Status |
| --- | ---: | --- |
| Primary key indexes | 12 | Preserved |
| Unique expression indexes | 2 | Installed; rebuilt with explicit ICU collation |
| Partial unique CEO index | 1 | Preserved from HF-43 |
| Priority nonunique FK indexes | 8 | Installed |
| Total | 23 | Initial inventory verified |

The two rebuilt indexes retain the same names; the installation script must define them with the explicit ICU collation. An installation must provide the deterministic `pg_catalog."und-x-icu"` collation. On an existing database, check for duplicates under the corrected comparison before changing the indexes; apply the replacement in a transaction and roll back if creation fails.

The user executed the HF-45 functional suite in PostgreSQL. After the collation correction, all 14 tests passed (281 ms for the reported execution). The suite accepted distinct country and category names, including accent distinctions; rejected duplicate names with the same spelling, case differences, surrounding spaces or accented case differences; and rejected duplicate-producing updates. Negative cases verified SQLSTATE 23505 and the intended unique index. Fixtures were rolled back.

Regression of HF-42, HF-43 and HF-44 remains pending at this review point. The execution time of the test suite is not an index performance benchmark; no performance improvement is claimed without a representative workload. The five geographic and conditional business-query candidates remain deferred.

## 9. Implementation decisions and review gates

The [HF-35 decision register](implementation-decisions.md) resolves OD-001 through OD-009 at the business-policy level. The physical revisions consist of the following changes:

| Item | HF-35 specification |
| --- | --- |
| CEO | is_ceo Boolean, NOT NULL, default FALSE; local active-CEO check and partial unique index. |
| Cancellation | Nullable cancel_date; date ordering and mutual exclusion with ship_date. |
| Delivery | Nullable delivery_postal_code. |
| Alternate names | Two explicit unique expression indexes instead of ordinary UNIQUE constraints; HF-45 fixes Unicode case conversion using explicit deterministic ICU collation. |
| Mandatory relationships | Atomic committed-state validation for required lines, carrier assignments and product/category/supplier associations. |
| Stock and lifecycle | Deduct at acceptance; adjust pending orders; restore once on cancellation/eligible deletion; protect terminal records. |
| Domains | BRL, line-level rounding, input-scale validation, nonblank mandatory text and effective dates. |

DDL structure is specified; individual implementation tasks record the installed constraints, routines, permissions and test results. HF-45 index decisions and validation are recorded in Section 8. No rule is considered enforced solely because it is documented.

## 10. Implementation handoff

Follow conventions.md and the version-controlled deployment sequence. The original design handoff below describes dependencies rather than a checklist of outstanding work:

1. Verify PostgreSQL environment and create the erp schema through a version-controlled script.
2. Define parent/reference tables, then master data, orders, order details and associations. Establish PKs, identity generation, local checks and mandatory properties.
3. Create named foreign keys and any remaining constraints without duplicate definitions; create the initial indexes in `sql/ddl/04_create_indexes.sql` after the table and FK scripts; implement agreed operational validation, transactional routines and permissions in the subsequent scripts. The CEO index is created in the HF-43 hierarchy script, not duplicated in the index script.
4. Load controlled synthetic reference, master and transactional data in a way that respects mandatory relationships and atomic business operations.
5. Test positive, negative and concurrent cases before performance tuning. Add selected indexes based on representative workload analysis.
6. Document setup, execution order, results and known limitations.

Filenames and directories follow conventions.md; the HF-35 documentation established the design handoff, and the implementation tasks supply the executable SQL. A graph with mandatory associations may require loading related entities in the same transaction even though table creation follows dependency order.

## 11. Review and validation scenarios

| Scenario | Expected outcome (design criteria; execution evidence recorded by implementation task) |
| --- | --- |
| New category/customer/employee/order without explicit ID | Identity generated when the remainder of the business operation is valid. |
| Duplicate country or category name after trimming and case normalization | Reject. |
| Invalid alpha-3 format or missing country reference | Reject. |
| Customer with shared phone; missing required phone | Shared phone allowed; missing required phone rejected. Blank required phone rejected by the validation layer. |
| Hire before sixteenth birthday; hire on sixteenth birthday | Reject; accept respectively, subject to other constraints. |
| Future termination or termination before hiring | Reject. |
| Stock defaults to zero; discontinued flag defaults to FALSE | Accept valid product registration with required category and supplier association. |
| Zero or NaN catalog/transaction price; negative or NaN freight | Reject. |
| Zero freight, 0% or 100% discount | Accept with a valid positive quantity and positive price. |
| Discount outside [0, 100]; zero/negative/fractional quantity | Reject under the complete input-validation strategy. |
| Two repeated product lines in one order | Accept only if total requested stock is available and other rules are met. |
| Two concurrent orders competing for insufficient stock | No over-allocation; reject or retry one operation if stock is insufficient. |
| Self-assignment or cycle in employee hierarchy | Reject; test concurrent graph mutations as well. |
| Duplicate association pair | Reject. |
| Commit an order without items or carriers, category without products, product without suppliers or supplier without products | Reject. |
| Dispatch precedes order creation | Reject. |
| Delete referenced customer, employee history, category, product or carrier | Reject as applicable to lifecycle and referential rules. |
| Delete eligible erroneous pending order | Restore allocated stock once; remove its lines and carrier assignments atomically. |
| Delete dispatched or cancelled order | Reject before cascade. |
| Cancel a pending order twice | First operation restores stock once and retains records; second operation rejected. |
| Set ship_date and cancel_date together | Reject. |
| Create two CEO rows or an active workforce without a CEO | Reject through uniqueness and final-state validation. |
| Dispatch an accepted pending order | Set dispatch date; do not deduct stock again. |
| Record a destination without a postal code | Accept. |
| Edit terminal order details or carrier assignments directly | Reject. |
| Supply future effective dates or nonrepresentable raw numeric input | Reject before committing the write. |
| Change catalog price or customer registration address | Historical order lines/delivery values remain unchanged. |
| Update a referenced identifier | Reject according to FK update policy. |

## 12. Diagram representation and acceptance

The physical diagram retains the logical model's four color classifications: gray (Reference Data), blue (Master Data), green (Transactional Data) and red (Associative Entities). Attribute notation is PK/FK/AK for key roles, NN for NOT NULL, NULL for nullable, AI for GENERATED ALWAYS AS IDENTITY, DF for explicit DEFAULT and CHK for check conditions. Solid lines identify relationships contributing to the child PK; dashed lines represent non-identifying relationships. The accompanying notes summarize referential actions, indexing candidates and advanced business rules. Detailed constraint names and enforcement strategies are maintained in this document rather than crowding the diagram.

The HF-35 model contains 12 tables, 70 columns, eight identity columns, four explicit defaults and 16 relationships (six identifying and ten non-identifying). The expanded model preserves the earlier physical structure. The reviewed Draw.io revision matched the logical field and relationship inventory; the author subsequently reported correcting delivery_postal_code nullability and the routing of the logical employee-country connection. Recheck final exports in the pull request.

### 12.1. Design acceptance and remaining work

- HF-33 and HF-34: completed according to the project workflow.
- HF-35: reconcile the revised Draw.io exports, this specification, the business rules and the dictionary. Review and merge through the project workflow.
- HF-36 through HF-44: schema, table, constraint and transactional-control implementation tasks completed according to the project workflow.
- HF-45: initial index inventory verified; 14/14 functional tests passed after the collation correction. Regression tests and task closure remain pending.
- Remaining validation: confirm the deployment sequence, execute outstanding regression tests, and assess the index workload with representative data.

## 13. PostgreSQL reference documentation

- [Data Types](https://www.postgresql.org/docs/current/datatype.html)
- [Numeric Types](https://www.postgresql.org/docs/current/datatype-numeric.html)
- [Identity Columns](https://www.postgresql.org/docs/current/ddl-identity-columns.html)
- [Constraints](https://www.postgresql.org/docs/current/ddl-constraints.html)
- [Indexes](https://www.postgresql.org/docs/current/indexes.html)
- [Multicolumn Indexes](https://www.postgresql.org/docs/current/indexes-multicolumn.html)
- [Collation Support](https://www.postgresql.org/docs/current/collation.html)
