# Business Rules

**Project:** Hungry Foods - ERP Database  
**Project stage:** Database Implementation  
**Status:** HF-35 business-policy baseline; SQL enforcement pending  
**Traceability:** 37 original questionnaire answers retained

## 1. Purpose and rule status

This document defines the expected behavior of the Hungry Foods transactional database. It complements [Project Requirements](requirements.md) and builds upon [Source ERP Model Analysis](source-model-analysis.md).

Rules describe the expected business behavior. PostgreSQL column types and enforcement strategies are documented in [physical-design.md](physical-design.md). No SQL implementation or executed tests are included here.

| Status | Meaning |
| --- | --- |
| Confirmed | Explicitly selected in the questionnaire or earlier project discussion. |
| Baseline | Established or recommended in the preceding requirements discussion; retained for review without claiming a new explicit approval. |
| Clarify | The response is recorded, but its precise operational interpretation or consistency with another rule requires confirmation. |
| Proposed | A suggested default or derived design rule that has not yet been approved. |
| Adopted | A design decision reflected in the reviewed logical or physical model; not necessarily an explicit questionnaire answer. |
| Adopted / Proposed | Historical status used when only part of a rule had been decided. |

The questionnaire superseded the earlier proposals of one supplier per product, one product line per order-product pair, a single supervisor per employee, and a single shipping company per order. During logical modeling, the CEO self-supervision exception (Q07) and zero-quantity allowance (Q20) were superseded by the revised policies BR-010 and BR-027. The original responses remain in Section 11 for traceability. The normalization review (HF-32) further refines BR-054 by adopting effective termination as the sole basis for derived employment status (NR-001). See [Normalization Review](normalization-review.md). HF-33 specifies the physical representation of that baseline. HF-35 resolves the operational policies and refines the logical and physical models. The rules below define business behavior; [Implementation Decisions](implementation-decisions.md) records the rationale, enforcement boundaries and remaining technical work.

## 2. Customers and countries

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-001 | A customer may exist without placing an order and may place any number of orders. | Q01; prior discussion | Confirmed |
| BR-002 | Each order belongs to exactly one customer. | Prior requirements | Baseline |
| BR-003 | Different customers may have the same name. | Q02 | Confirmed |
| BR-004 | Each customer must be associated with one existing country. | Q04; prior discussion | Confirmed |
| BR-005 | Each customer must have a telephone number. | Q03 | Confirmed |
| BR-006 | An order's delivery address may differ from the customer's registered address. | Prior discussion | Confirmed |

## 3. Employees and organizational hierarchy

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-007 | An employee may be responsible for multiple orders; an employee need not have an assigned order. | Prior requirements | Baseline |
| BR-008 | Each order must have exactly one responsible employee. | Q05; source model | Confirmed |
| BR-009 | An employee may have multiple direct supervisors. | Q06 | Confirmed |
| BR-010 | The CEO must be active and must not have a supervisor. Every other active employee must have at least one active direct supervisor. Self-supervision and circular reporting relationships are prohibited. | Q07; logical modeling; HF-35 | Confirmed |
| BR-011 | An employee's hiring date must not precede their birth date. | Q08 | Confirmed |
| BR-012 | An employee must be at least 16 years old on the hiring date. | Q09 | Confirmed |

The age rule is a fictional business requirement, evaluated at hiring rather than using the employee's current age. It does not establish employment-law compliance.

Multiple direct supervisors are represented by `employee_supervisors`, with `employee_id` and `supervisor_id` both referencing `employees.employee_id`. The composite primary key prevents duplicate reporting associations. The CEO has no supervisor association in the employee role; this is not represented by a self-reference or a null foreign key. The hierarchy is a directed acyclic graph (DAG), allowing multiple supervisors without cycles. Both diagrams retain general optional-many participation; the minimum for active non-CEO employees is conditional and must be enforced separately. HF-35 identifies the CEO with the required Boolean is_ceo. A partial unique index prevents more than one CEO; the final-state check ensures exactly one when there are active employees. Active reporting links must reference active employees in both roles. Termination and succession update the role and affected links in one transaction. Historical reporting relationships are outside scope (BR-062, BR-068). A foreign key alone cannot enforce these policies. For BR-010, active employment is determined by the absence of an effective termination date under BR-054; the normalized model does not store an independent active-status Boolean.

## 4. Products, categories, suppliers, and inventory

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-013 | Each product belongs to exactly one category. | Q10; prior requirements | Confirmed |
| BR-014 | A category may not exist without an associated product. | Q12 | Confirmed |
| BR-015 | Each product is associated with at least one supplier and may have several suppliers; a supplier may provide several products. | Q11; prior supplier discussion | Confirmed |
| BR-016 | A supplier may not exist without an associated product. | Q13 | Confirmed |
| BR-017 | Different products may have the same name. | Q14 | Confirmed |
| BR-018 | A product's catalog unit price must be greater than zero. | Q15 | Confirmed |
| BR-019 | Available stock cannot be negative. | Q16 | Confirmed |
| BR-020 | A discontinued product may still be sold. | Q17 | Confirmed |
| BR-021 | Sales of discontinued products are subject to the same stock availability rules as other products. | Q17, Q25 | Baseline |

The product-supplier relationship is many-to-many. The logical model resolves it through `product_suppliers`, with the composite primary key (`product_id`, `supplier_id`). Each pair represents one sourcing association. Supplier-specific contracts, prices, and effective dates are outside the current model.

BR-014 and BR-016 impose minimum participation in the reverse direction: a category and a supplier must each have at least one product. These rules are stronger than ordinary foreign-key requirements. A new category or supplier and its first product association are established atomically. No committed state may contain an unassociated category or supplier, or a product without a supplier. Removing or reassigning the last associated product must be rejected unless the same operation removes an otherwise eligible parent or restores its minimum participation (BR-070).

## 5. Orders, order lines, pricing, and inventory allocation

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-022 | Orders and products have a many-to-many relationship. | Prior discussion; Q19 | Baseline |
| BR-023 | An order must contain at least one order line; empty orders are not allowed. | Q18 | Confirmed |
| BR-024 | The same product may appear on multiple lines of a single order. | Q19 | Confirmed |
| BR-025 | Each order line belongs to one order and refers to one product. | Prior analysis | Baseline |
| BR-026 | Quantity represents the number of units of the product on an individual order line. | Prior discussion | Baseline |
| BR-027 | Order line quantities must be positive whole numbers. Zero, negative, and fractional quantities are prohibited. | Q20 to Q21; revised during logical modeling | Confirmed |
| BR-028 | Discounts are percentage-based rather than fixed monetary amounts. | Q22 | Confirmed |
| BR-029 | A discount of 100% is permitted. | Q23 | Confirmed |
| BR-030 | The transaction unit price may differ from the current catalog unit price. | Q24 | Confirmed |
| BR-031 | The allowed discount range is from 0% to 100%, inclusive. Negative discounts and discounts greater than 100% are prohibited in the physical-design baseline. | Q22 to Q23; HF-33 | Adopted |
| BR-032 | The unit price and discount agreed for each sale are recorded independently of future catalog price changes. | Prior requirements | Baseline |
| BR-033 | Catalog and transaction unit prices must be finite and greater than zero in the physical-design baseline. A 100% discount may result in a zero net line amount. | Q15, Q23 to Q24; HF-33 | Adopted |
| BR-034 | The quantity ordered for a product must not exceed its available stock. Quantities from repeated lines of the same product must be evaluated together. | Q25, Q19 | Confirmed |
| BR-035 | An order, its required lines and carrier assignments must be established atomically. No committed order may lack either lines or carrier assignments. | Q18; HF-35 | Confirmed |
| BR-036 | Stock must be deducted at order acceptance. Repeated product lines must be aggregated; pending-order edits apply only the change in allocation. Cancellation or eligible deletion restores the allocation exactly once. Concurrent writes must prevent over-allocation. Dispatch does not deduct stock again. | Q16, Q25; HF-35 | Confirmed |

### 5.1. Data grain and repeated products

The logical model retains `orders` at one row per order and `order_details` at one row per individual order line. This preserves order-level information independently of its products and allows each line to carry its own quantity, transaction unit price, and discount.

Because repeated products are explicitly allowed, the pair (`order_id`, `product_id`) cannot uniquely identify an order line. The logical model uses the surrogate primary key `order_detail_id`. Neither foreign key is individually unique, and the order-product pair must not be constrained to be unique.

Example of a valid repeated-product structure, subject to sufficient stock:

| Order | Line | Product | Quantity | Transaction unit price | Discount |
| --- | --- | --- | ---: | ---: | ---: |
| 1001 | 1 | Coffee | 2 | 15.00 | 0% |
| 1001 | 2 | Coffee | 3 | 15.00 | 10% |
| 1001 | 3 | Rice | 4 | 10.00 | 0% |

The total requested coffee quantity is five units. If only four units are available, the order must be rejected or adjusted before acceptance; validating each coffee line in isolation would incorrectly allow the order.

### 5.2. Positive quantities and order validity

The original Q20 answer (`somente 0`) allowed zero but not negative quantities. During logical modeling, that allowance was superseded by BR-027: every order line must contain at least one whole unit. Zero-quantity placeholders are not allowed. A valid order must have at least one line under BR-023.

Free goods are represented by a positive quantity and a 100% discount, not a zero quantity. This preserves the number of units that must be accounted for in inventory even when net sales revenue is zero. The physical design must ensure that fractional inputs are rejected rather than silently rounded or coerced before validation.

### 5.3. Historical amounts

All monetary values are in BRL. Net line amount is quantity multiplied by transaction unit price, reduced by the percentage discount, then rounded to two decimal places. The merchandise total is the sum of rounded line amounts; the order total adds freight once. Prices and freight use NUMERIC(12,2); percentage points use NUMERIC(5,2), from 0 to 100. Discount defaults to 0. Reject input that would lose precision or require rounding during conversion to the declared storage scale. Tax calculations and multicurrency conversion are outside scope. Dispatched and cancelled transaction values are retained; only pending orders may be edited (BR-063, BR-064).

## 6. Shipping and delivery

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-037 | Each order records its own delivery destination. | Prior discussion | Confirmed |
| BR-038 | The delivery country must reference an existing country. | Prior requirements | Baseline |
| BR-039 | Changing a customer's registered address does not retroactively change historical order destinations. | Prior discussion | Baseline |
| BR-040 | A shipping company may be associated with multiple orders. | Prior requirements | Baseline |
| BR-041 | An order must have at least one assigned shipping company. | Q26 | Confirmed |
| BR-042 | An order may have multiple shipping companies. | Q27 | Confirmed |
| BR-043 | Freight may be zero. | Q28 | Confirmed |
| BR-044 | Freight cannot be negative. | Q29 | Confirmed |
| BR-045 | An order that has not been dispatched has no dispatch date. | Prior discussion | Confirmed |
| BR-046 | A dispatch date cannot precede the order date. | Q30 | Confirmed |
| BR-047 | The delivery country may differ from the customer's registered country. | Q31 | Confirmed |
| BR-048 | An order has one full-order dispatch event and one total freight amount. Multiple carrier assignments do not represent independent or partial shipments. | Q27; HF-35 | Confirmed |

Orders and shipping companies have a many-to-many relationship resolved through `order_shippers`, with composite primary key (`order_id`, `shipper_id`). Carrier assignments are distinct from dispatch events. The current logical model keeps `ship_date` and `freight_cost` on `orders`; it does not represent partial dispatches, shipment tracking, or individual carrier charges. This is the approved full-dispatch policy (OD-004). Dispatch is only permitted from the pending state. If independent shipments become a requirement, the conceptual and logical models must be revised.

## 7. Shared geographic data and reporting

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-049 | Each employee must be associated with one existing country. | Logical-model baseline | Adopted |
| BR-050 | Each shipping company must be associated with one existing country. | Logical-model baseline | Adopted |
| BR-051 | Historical sales calculations must use order-line transaction prices and discounts, not current catalog prices. | Prior discussion | Baseline |

The following additional rules record decisions introduced during logical modeling. New identifiers are appended rather than renumbering existing rules.

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-059 | Each supplier must be associated with one existing country. | Logical-model baseline; conceptual model revision | Adopted |
| BR-060 | Each country has a mandatory unique ISO 3166-1 alpha-3 code and a mandatory name that is unique after trimming and case normalization. | Reference modeling; HF-35 | Confirmed |
| BR-061 | Each category has a mandatory name that is unique after trimming and case normalization. | Reference modeling; HF-35 | Confirmed |

The logical model uses `countries.country_code` as a natural primary key and `country_name` as an alternate key. `categories.category_id` is its primary key and `category_name` is an alternate key. HF-33 adopts ISO 3166-1 alpha-3 codes, stored as VARCHAR(3). The check verifies the three uppercase ASCII letters, while controlled reference loading establishes actual membership in the catalog. Country and category names use case-insensitive uniqueness after trimming. This does not imply accent-insensitive equivalence. Required text must not be blank; missing optional text is NULL (BR-065). Country references alone do not provide a complete tax or freight calculation system. Phone numbers are not assumed to be unique identifiers; shared business telephone numbers are permitted by the current logical design.

## 8. Record lifecycle and historical preservation

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-052 | A product associated with historical orders must not be deleted. | Q32 | Confirmed |
| BR-053 | A customer who has placed an order must not be deleted. | Q33 | Confirmed |
| BR-054 | Former employees must be retained, with their effective termination date recorded. Active employment is derived from termination_date being absent; future scheduled termination, temporary inactivity, rehiring and multiple employment periods are outside scope. | Q34; NR-001; HF-35 | Confirmed |
| BR-055 | A category with associated products must not be deleted. | Q35 | Confirmed |
| BR-056 | Dispatched and cancelled orders must not be deleted or edited through normal operations. Administrative deletion is limited to an erroneous pending order, after validation of eligibility. | Q36; HF-35 | Confirmed |
| BR-057 | When an order is eligible for deletion, all its associated order lines must be deleted with it. | Q37 | Confirmed |
| BR-058 | Carrier assignments and order lines are removed on an eligible order deletion. Restore the pending allocation exactly once in the same transaction. Cancellation instead retains the order, lines and carrier assignments. | Q37; HF-35 | Confirmed |

Under BR-054, `employees.termination_date` is absent for an active employee. Active status is derived as `termination_date IS NULL`; the former stored `is_active` attribute was removed in NR-001. The CEO flag is an independent fact about organizational role, not employment status. Former employees remain available to existing historical orders. New order assignments must refer to active employees. Termination removes affected current reporting links and requires valid replacements for active employees, with CEO succession coordinated in the same transaction where applicable.

An accepted order starts pending, with neither ship_date nor cancel_date populated. A pending order may be edited, dispatched, cancelled or administratively deleted if it was recorded in error. Dispatch and cancellation are mutually exclusive terminal states. Cancellation retains the record and restores allocated stock; an eligible deletion cascades to order lines and carrier assignments and restores stock. The terminal state and its recorded facts cannot be changed through ordinary business operations.

A populated category cannot be deleted (BR-055). Reassign products before removing the category as part of one valid atomic operation. Supplier-product changes likewise must preserve mandatory participation and historical order references. The model does not store historical sourcing associations.

### 8.1. HF-35 additional rules

New identifiers extend the rule inventory without renumbering BR-001 through BR-061.

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-062 | Identify the CEO with an independent required Boolean flag. Exactly one CEO must exist when the company has active employees; no CEO may be recorded when there are none. | HF-35; OD-009 | Confirmed |
| BR-063 | Use BRL for all monetary amounts. Round each net line amount to two decimal places, then sum the rounded amounts and add freight once. Store the transaction price and discount rather than calculated totals. | HF-35; OD-006 | Confirmed |
| BR-064 | Validate original monetary and percentage inputs for representable precision and scale before conversion; do not silently round input. Quantities and stock inputs must be whole units. | HF-35; OD-002, OD-006 | Confirmed |
| BR-065 | Required text must be nonblank. Missing optional text is stored as NULL; phone numbers, extensions and postal codes remain textual. | HF-35; OD-008 | Confirmed |
| BR-066 | Delivery postal code is optional, as is delivery region. Delivery recipient, address, city and country remain required. | HF-35; OD-008 | Confirmed |
| BR-067 | Recorded birth, hire, departure, order, dispatch and cancellation dates are finite, effective calendar dates and cannot be in the future at admission. Cancellation and dispatch dates cannot precede order placement. | HF-35; OD-007, OD-008 | Confirmed |
| BR-068 | Only active employees may hold the CEO role, participate in current reporting relationships or receive new order assignments. When an employee leaves, remove obsolete reporting links, reassign supervision as needed and preserve historical employee/order records. Complete CEO succession atomically. | HF-35; OD-007, OD-009 | Confirmed |
| BR-069 | Orders are pending when both ship_date and cancel_date are absent, dispatched when ship_date is present, and cancelled when cancel_date is present. The last two dates must never both be present. Only pending orders can transition to a terminal state. | HF-35; OD-005, OD-007 | Confirmed |
| BR-070 | Minimum participation is evaluated in the final committed state of atomic operations. Add, reassign or remove required associations without leaving an existing category, supplier, product or order below its minimum. | HF-35; OD-003 | Confirmed |

The stock and lifecycle rules refer to accepted orders, not abandoned shopping carts or unpaid reservations. The model tracks a current available balance rather than a stock movement ledger.

## 9. Relationship cardinalities : logical-model baseline

These are business multiplicities, not final DDL. `0..*` means zero or many, `1..*` means one or many, `1` means exactly one, and `0..1` means zero or one. A minimum child count may require validation beyond a foreign key.

| Relationship | Number of right-side records per left-side record | Number of left-side records per right-side record | Status / note |
| --- | --- | --- | --- |
| Customer → Order | 0..* | 1 | Q01; baseline order ownership |
| Country → Customer | 0..* | 1 | Q04 |
| Country → Employee | 0..* | 1 | BR-049; adopted logical model |
| Country → Shipping company | 0..* | 1 | BR-050; adopted logical model |
| Country → Supplier | 0..* | 1 | BR-059; new relationship in both models |
| Country → Order (destination) | 0..* | 1 | Baseline |
| Employee → Order | 0..* | 1 | Q05 |
| Employee (supervisor) → Employee (report) | 0..* | 0..* | BR-009 to BR-010; CEO: zero supervisors; other active employees: 1..* active supervisors; inactive employees have no current links |
| Category → Product | 1..* | 1 | Q10, Q12 |
| Supplier → Product | 1..* | 1..* | Q11, Q13; product supplier mandatory in prior requirements |
| Order → Order line | 1..* | 1 | Q18 |
| Product → Order line | 0..* | 1 | Q19; baseline line ownership |
| Shipping company → Order | 0..* | 1..* | Q26, Q27 |

## 10. Logical design decisions and implementation implications

| Requirement change | Design implication |
| --- | --- |
| Multiple suppliers per product | `product_suppliers` uses (`product_id`, `supplier_id`) as its composite primary key. |
| Multiple direct supervisors | `employee_supervisors` uses (`employee_id`, `supervisor_id`) as its composite primary key; both columns reference `employees`. |
| Repeated products in an order | `order_details.order_detail_id` is a surrogate primary key; the order-product pair is not unique. |
| Multiple shipping companies | `order_shippers` uses (`order_id`, `shipper_id`) as its composite primary key. Independent shipments remain outside the current baseline. |
| Mandatory related records on both sides | Plan atomic creation and cross-record validation of minimum cardinality. |
| Stock checks with repeated products | Validate total quantities by product and protect allocation against concurrent orders. |
| Historical preservation | Separate catalog and transaction facts, retain referenced historical entities, and evaluate deletion restrictions. |
| Effective employee termination (NR-001) | Retain `termination_date`; remove the stored `is_active` attribute and derive active status from the absence of effective termination. |
| CEO identification | `employees.is_ceo` stores organizational role, distinct from employment status. |
| Order cancellation | `orders.cancel_date` stores the cancellation event; order status is derived from dispatch and cancellation dates. |
| International destination | `orders.delivery_postal_code` may be absent. |

The normalized logical target contains 12 tables, 70 attributes and 16 foreign-key relationships: `countries`, `categories`, `customers`, `employees`, `suppliers`, `products`, `shippers`, `orders`, `order_details`, `employee_supervisors`, `product_suppliers`, and `order_shippers`. The conceptual model contains nine entities and 13 relationships. See [conceptual model](diagrams/conceptual-data-model.drawio) and [logical model](diagrams/logical-data-model.drawio).

The six identifying relationships belong to the three composite-key association tables; the remaining ten are non-identifying. The following cardinalities apply to the associative tables after resolving the conceptual many-to-many relationships:

| Parent entity | Association table / role | Parent records per association | Associations per parent |
| --- | --- | --- | --- |
| `employees` | `employee_supervisors.employee_id` | 1 | 0..* (conditional minimum under BR-010) |
| `employees` | `employee_supervisors.supervisor_id` | 1 | 0..* |
| `products` | `product_suppliers.product_id` | 1 | 1..* |
| `suppliers` | `product_suppliers.supplier_id` | 1 | 1..* |
| `orders` | `order_shippers.order_id` | 1 | 1..* |
| `shippers` | `order_shippers.shipper_id` | 1 | 0..* |

The normalized model includes order-level delivery attributes, a separate transaction unit price in order lines, `termination_date` for employees, and `is_discontinued` for products. Active employment is derived rather than stored (NR-001). Attribute-level domains, nullability and uniqueness are documented in the [Data Dictionary](data-dictionary.md). The [Normalization Review](normalization-review.md) evaluates the 12 relations against 1NF, 2NF and 3NF. The physical design originated in HF-33 and was revised in HF-35 to include 14 baseline check conditions, updated integrity indexes and the new column definitions. See [Physical Design](physical-design.md) and [Implementation Decisions](implementation-decisions.md) for enforcement strategies.

## 11. Questionnaire traceability

All 37 original responses are retained here. Q07 and Q20 are explicitly superseded by later decisions; Q34 is refined by HF-32 (NR-001) without changing its original answer. Historical answers must be interpreted using the current rules. The HF-35 policy decisions refine their operational interpretation without changing these original responses.

| Question | Answer | Recorded meaning | Rule(s) |
| --- | --- | --- | --- |
| Q01 | Yes | Customers may exist without orders. | BR-001 |
| Q02 | Yes | Duplicate customer names allowed. | BR-003 |
| Q03 | Yes | Customer phone required. | BR-005 |
| Q04 | Yes | Customer country required. | BR-004 |
| Q05 | Yes | Responsible employee required. | BR-008 |
| Q06 | Yes | Multiple direct supervisors allowed. | BR-009 |
| Q07 | Yes (CEO only) | Original: self-supervision permitted only for CEO. Superseded: no self-supervision for anyone; CEO has no supervisor; other active employees require at least one. | BR-010 |
| Q08 | No | Hiring cannot precede birth. | BR-011 |
| Q09 | Yes, minimum 16 years | Minimum age at hiring. | BR-012 |
| Q10 | One only | Exactly one category per product. | BR-013 |
| Q11 | Multiple suppliers allowed | Many-to-many sourcing. | BR-015 |
| Q12 | No | Empty categories prohibited. | BR-014 |
| Q13 | No | Suppliers without products prohibited. | BR-016 |
| Q14 | Yes | Duplicate product names allowed. | BR-017 |
| Q15 | No | Zero catalog price prohibited. | BR-018 |
| Q16 | No | Negative stock prohibited. | BR-019 |
| Q17 | Yes | Discontinued products may be sold. | BR-020 |
| Q18 | No | Empty orders prohibited. | BR-023, BR-035 |
| Q19 | Yes | Repeated products allowed on separate lines. | BR-024 |
| Q20 | Zero only (`somente 0`) | Original: zero permitted, negative prohibited. Superseded: only positive whole-number quantities are permitted. | BR-027 |
| Q21 | No | Fractional sale quantities prohibited. | BR-027 |
| Q22 | Percentage | Percentage discounts. | BR-028 |
| Q23 | Yes | 100% discount allowed. | BR-029, BR-033 |
| Q24 | Yes | Transaction price may differ from catalog. | BR-030 |
| Q25 | No | Orders cannot exceed available stock. | BR-034 |
| Q26 | No | At least one shipping company required. | BR-041 |
| Q27 | Yes | Multiple shipping companies allowed. | BR-042, BR-048 |
| Q28 | Yes | Free shipping allowed. | BR-043 |
| Q29 | No | Negative freight prohibited. | BR-044 |
| Q30 | No | Dispatch cannot precede order. | BR-046 |
| Q31 | Yes | International delivery destination permitted. | BR-047 |
| Q32 | No | Historical products cannot be deleted. | BR-052 |
| Q33 | No | Customers with orders cannot be deleted. | BR-053 |
| Q34 | Mark inactive only | Original: former employees retained and marked inactive. Refined in HF-32: record effective termination and derive inactivity without a stored status flag. | BR-054 |
| Q35 | No | Populated categories cannot be deleted. | BR-055 |
| Q36 | No | Dispatched orders cannot be deleted. | BR-056 |
| Q37 | Yes | Delete lines with an eligible deleted order. | BR-057 |

## 12. Decision register: resolved and outstanding items

HF-35 resolves the business-policy questions carried over from modeling. The SQL implementation and validation remain pending; technical choices that do not change the approved model are tracked in [Implementation Decisions](implementation-decisions.md).

| ID | Topic | Status | Resolution |
| --- | --- | --- | --- |
| OD-001 | CEO and reporting hierarchy | Resolved | CEO has no supervisor; other active employees need active direct supervision. No self-reference or cycles. |
| OD-002 | Zero quantities | Resolved | Strictly positive, whole-unit line quantities; validate original input before coercion. |
| OD-003 | Minimum participation | Resolved policy | Atomic creation, reclassification and removal; minimum associations required at commit. Locking and deferred validation are implementation work. |
| OD-004 | Multi-carrier semantics | Resolved | Full-order dispatch only; one dispatch date and one freight total, multiple carriers. |
| OD-005 | Inventory accounting | Resolved | Deduct at acceptance, adjust pending allocations by difference, restore once on cancellation/eligible deletion; dispatch makes no second deduction. |
| OD-006 | Price and discount | Resolved | BRL, exact decimal input, finite positive prices, 0 to 100 percentage points, round net lines before summing; terminal history protected. |
| OD-007 | Record lifecycle | Resolved | Effective departures; active-only new assignments/current links, atomic succession; pending edits and exceptional deletion; retain terminal orders and former employees. |
| OD-008 | Reference and attribute domains | Resolved policy | Controlled ISO alpha-3 reference data; case-insensitive trimmed country/category names, nonblank required text, nullable missing optional text and optional delivery postal code; effective finite dates. |
| OD-009 | CEO identification | Resolved | Explicit is_ceo flag, at most one via partial unique index; require one if workforce is active, validate across changes. |

The exact database programming, permission model, locking order, date edge-case tests and environment settings will be verified before the affected code is treated as complete.

## 13. Acceptance and validation scenarios

The scenarios below describe expected business behavior; they are not executed database tests. They serve as input to integrity tests; no actual test results are claimed.

| Scenario | Expected result | Rule(s) |
| --- | --- | --- |
| Register a customer without orders but with a phone and valid country. | Accept. | BR-001, BR-004 to BR-005 |
| Register a customer without a phone or with an unknown country. | Reject. | BR-004 to BR-005 |
| Assign two direct supervisors to an employee. | Accept, subject to hierarchy policy. | BR-009 |
| Register the CEO without a supervisor. | Accept, subject to other requirements. | BR-010 |
| Assign a supervisor to the CEO. | Reject. | BR-010 |
| Assign any employee, including the CEO, as their own supervisor. | Reject. | BR-010 |
| Commit an active non-CEO employee without a supervisor. | Reject. | BR-010 |
| Create an indirect cycle in the reporting hierarchy. | Reject. | BR-010 |
| Hire an employee before their sixteenth birthday. | Reject. | BR-012 |
| Assign a product to two distinct suppliers. | Accept. | BR-015 |
| Repeat an identical product-supplier, order-shipper or employee-supervisor association. | Reject under the composite-key design. | Section 10 |
| Register an employee, supplier or carrier without a valid country. | Reject under the adopted logical-model baseline. | BR-049 to BR-050, BR-059 |
| Register a duplicate country code, country name or category name. | Reject, including names that differ only in case or surrounding spaces. | BR-060 to BR-061 |
| Persist an empty category or supplier. | Reject at commit unless participation is restored within the same valid transaction. | BR-014, BR-016 |
| Register a product with catalog price zero or negative stock. | Reject. | BR-018 to BR-019 |
| Register a non-finite monetary amount or a zero transaction unit price. | Reject under the HF-33 physical baseline. | BR-018, BR-033, BR-044 |
| Apply a discount below 0% or above 100%. | Reject under the HF-33 physical baseline. | BR-031 |
| Sell a discontinued product with sufficient stock. | Accept. | BR-020 to BR-021 |
| Persist an empty order. | Reject. | BR-023 |
| Register two lines for the same product. | Accept when stock and other rules are satisfied. | BR-024, BR-034 |
| Register fractional or negative quantity. | Reject. | BR-027 |
| Register a zero-quantity line. | Reject. | BR-027 |
| Register a line with a positive whole-number quantity and sufficient stock. | Accept, subject to other rules. | BR-027, BR-034 |
| Apply a discount of 100% to a valid positive-quantity line. | Accept; net line amount is zero and the quantity still counts toward stock requirements. | BR-027, BR-029, BR-034 |
| Change the catalog price after a sale. | Historical transaction price remains unchanged. | BR-032, BR-051 |
| Request two lines of 3 units each when only 5 units are available. | Reject or adjust before acceptance. | BR-034 |
| Assign no carrier to an order. | Reject as a valid persisted order. | BR-041 |
| Assign two carriers to one order. | Accept. | BR-042 |
| Register zero freight or a destination in another valid country. | Accept. | BR-043, BR-047 |
| Register negative freight or dispatch before the order date. | Reject. | BR-044, BR-046 |
| Delete a product or customer referenced by historical orders. | Reject. | BR-052 to BR-053 |
| Register an employee without an effective termination date. | Derived active status is true. | BR-054 |
| Record an employee's effective departure. | Retain the employee, record the effective termination date, and derive active status as false. | BR-054 |
| Record a future scheduled termination or a termination before hiring as an effective departure. | Reject under the approved effective-termination policy. | BR-054 |
| Attempt to store a separate employee active-status flag. | Not applicable to the normalized relation; status is derived. | BR-054; NR-001 |
| Reference a former employee from an existing historical order. | Preserve the employee record and the historical reference. | BR-054, BR-008 |
| Delete a populated category. | Reject. | BR-055 |
| Delete an already dispatched order. | Reject. | BR-056 |
| Delete an order whose deletion is permitted. | Remove order lines and carrier assignments atomically; restore the pending allocation exactly once. | BR-057 to BR-058 |

| Additional HF-35 scenario | Expected result | Rule(s) |
| --- | --- | --- |
| Add a second CEO or commit an active workforce without a CEO. | Reject. | BR-010, BR-062 |
| Terminate an employee who supervises other active employees without replacements. | Reject if the final hierarchy is invalid. | BR-068 |
| Accept an order for six units split across repeated product lines. | Deduct six units once if sufficient stock exists. | BR-034, BR-036 |
| Increase or decrease a pending allocation. | Apply the net change to stock atomically. | BR-036 |
| Cancel an accepted pending order, then try to cancel it again. | Restore stock once; reject the repeated transition; retain historical records. | BR-036, BR-069 |
| Attempt to dispatch a cancelled order or cancel a dispatched order. | Reject. | BR-069 |
| Attempt to edit or delete a terminal order or its line/carrier history. | Reject. | BR-056 |
| Supply excess decimal precision, nonblank-required text consisting only of spaces, or a future effective date. | Reject at the applicable validation boundary. | BR-064, BR-065, BR-067 |
| Register a valid destination without a postal code. | Accept. | BR-066 |

## 14. Implementation handoff

HF-35 retains BR-001 through BR-061 and all 37 original questionnaire responses, and adds BR-062 through BR-070. The physical specification and implementation decisions define the enforcement plan. Minimum participation, reporting-graph validation, stock allocation, terminal-state protection and conditional deletion require more than foreign keys and row-level checks alone. The acceptance scenarios have not been executed.

See [Physical Design](physical-design.md) for constraint names, all referential actions and indexing candidates, and [Data Dictionary](data-dictionary.md) for all column specifications.
