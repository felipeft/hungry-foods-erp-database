# Business Rules

**Project:** Hungry Foods - ERP Database  
**Epic:** Database Modeling  
**Task:** Define business rules and requirements  
**Status:** Physical-design baseline, 37 original questionnaire answers retained  
**Revision stage:** HF-33: Design physical data model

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
| Adopted / Proposed | One part of a rule is specified; the other part remains a proposal. |

The questionnaire superseded the earlier proposals of one supplier per product, one product line per order-product pair, a single supervisor per employee, and a single shipping company per order. During logical modeling, the CEO self-supervision exception (Q07) and zero-quantity allowance (Q20) were superseded by the revised policies BR-010 and BR-027. The original responses remain in Section 11 for traceability. The normalization review (HF-32) further refines BR-054 by adopting effective termination as the sole basis for derived employment status (NR-001). See [Normalization Review](normalization-review.md). HF-33 specifies the physical representation of that baseline. The rules below remain the source for business behavior; the decision register tracks open implementation and lifecycle questions.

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
| BR-010 | The CEO must not have a supervisor. Every other active employee must have at least one direct supervisor. Self-supervision and circular reporting relationships are prohibited. | Q07; revised during logical modeling | Confirmed |
| BR-011 | An employee's hiring date must not precede their birth date. | Q08 | Confirmed |
| BR-012 | An employee must be at least 16 years old on the hiring date. | Q09 | Confirmed |

The age rule is a fictional business requirement, evaluated at hiring rather than using the employee's current age. It does not establish employment-law compliance.

Multiple direct supervisors are represented by `employee_supervisors`, with `employee_id` and `supervisor_id` both referencing `employees.employee_id`. The composite primary key prevents duplicate reporting associations. The CEO has no supervisor association in the employee role; this is not represented by a self-reference or a null foreign key. The hierarchy is a directed acyclic graph (DAG), allowing multiple supervisors without cycles. Both diagrams retain general optional-many participation; the minimum for active non-CEO employees is conditional and must be enforced separately. The method for identifying the CEO, ensuring the intended single top-level role, and handling inactive supervisors and historical associations remains to be specified (OD-007 and OD-009). A foreign key alone cannot enforce these policies. For BR-010, active employment is determined by the absence of an effective termination date under BR-054; the normalized model does not store an independent active-status Boolean.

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

BR-014 and BR-016 impose minimum participation in the reverse direction: a category and a supplier must each have at least one product. These rules are stronger than ordinary foreign-key requirements. Proposed operational interpretation: a new category or supplier and its first product association are established atomically, and no committed state may contain an unassociated category or supplier. Removing or reassigning the last associated product must be rejected unless the same operation removes the otherwise valid-to-delete parent or restores its minimum participation. Confirm this interpretation before finalizing the lifecycle design.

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
| BR-035 | An order and its required lines should be created atomically so that no empty order becomes a valid committed record. | Q18 | Proposed |
| BR-036 | Concurrent orders must not allocate the same available units beyond stock availability; the exact reservation, deduction, cancellation, and release policy remains open. | Q16, Q25 | Proposed |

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

The proposed net line amount is quantity multiplied by transaction unit price and reduced by discount_percentage / 100. Freight remains separate. HF-33 selects NUMERIC(12,2) for prices and freight and NUMERIC(5,2) for percentage points from 0 to 100. Discount defaults to 0. Currency, rounding stage, input-scale handling, tax treatment and historical price-correction policy remain open (OD-006). Totals must not mix currencies without a defined conversion policy.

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
| BR-048 | The current logical model records one order-level dispatch date and one total freight amount per order, independently of its carrier assignments. Separate dispatch events and per-carrier freight are not represented in this baseline. | Q27; logical-model baseline | Adopted |

Orders and shipping companies have a many-to-many relationship resolved through `order_shippers`, with composite primary key (`order_id`, `shipper_id`). Carrier assignments are distinct from dispatch events. The current logical model keeps `ship_date` and `freight_cost` on `orders`; it does not represent partial dispatches, shipment tracking, or individual carrier charges. This is the adopted structural baseline, subject to operational review (OD-004). If independent shipments become a requirement, the conceptual and logical models must be revised.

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
| BR-060 | Each country has a mandatory, unique country code and a mandatory, unique country name within the reference catalog. | Reference Data modeling exercise | Adopted |
| BR-061 | Each category has a mandatory, unique category name within the product category catalog. | Reference Data modeling exercise | Adopted |

The logical model uses `countries.country_code` as a natural primary key and `country_name` as an alternate key. `categories.category_id` is its primary key and `category_name` is an alternate key. HF-33 adopts ISO 3166-1 alpha-3 codes, stored as VARCHAR(3). The check verifies the three uppercase ASCII letters, while controlled reference loading establishes actual membership in the catalog. Name normalization and comparison remain open. Country references alone do not provide a complete tax or freight calculation system. Phone numbers are not assumed to be unique identifiers; shared business telephone numbers are permitted by the current logical design.

## 8. Record lifecycle and historical preservation

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-052 | A product associated with historical orders must not be deleted. | Q32 | Confirmed |
| BR-053 | A customer who has placed an order must not be deleted. | Q33 | Confirmed |
| BR-054 | An employee who leaves the company must be retained rather than deleted, and the effective employment termination date must be recorded. An employee is active if and only if no effective termination date has been recorded. Employment status is derived and is not stored as an independent attribute. Scheduled future termination dates and temporary inactivity states are outside the current scope. | Q34; HF-32 normalization refinement (NR-001) | Confirmed |
| BR-055 | A category with associated products must not be deleted. | Q35 | Confirmed |
| BR-056 | An order that has already been dispatched must not be deleted. | Q36 | Confirmed |
| BR-057 | When an order is eligible for deletion, all its associated order lines must be deleted with it. | Q37 | Confirmed |
| BR-058 | Carrier assignments are removed when an eligible order is deleted under the physical-design baseline. Any reserved stock should be released according to the eventual stock policy. | Q37; Q25 to Q27; HF-33 | Adopted / Proposed |

Under BR-054, `employees.termination_date` is optional for an active employee and records only an effective departure when present. It must not precede the hiring date or represent a future scheduled departure. Active status is derived as `termination_date IS NULL`; the former stored `is_active` attribute is removed under NR-001. Former employees remain available to existing historical references. Rehire semantics, supervisor eligibility and new order assignment policies for former employees remain open (OD-007). Temporary suspension, leave and other independent inactivity states are not modeled.

The questionnaire does not define which undispatched orders may be deleted, whether cancellation is a separate state or how historical associations are retained. Do not treat every undispatched order as eligible for deletion. HF-33 uses ON DELETE CASCADE for order_details and order_shippers only after authorization; the other 14 foreign keys use ON DELETE RESTRICT. All 16 use ON UPDATE RESTRICT.

The rules for categories create an important lifecycle implication: a category cannot remain empty (BR-014), yet a populated category cannot be deleted (BR-055). A proposed permitted operation is to reassign all its products and remove the now-unassociated category within one atomic business operation. Confirm that this is acceptable, or document that categories are effectively retained permanently. The equivalent supplier lifecycle and historical sourcing retention are still open.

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
| Employee (supervisor) → Employee (report) | 0..* | 0..* | BR-009 to BR-010; CEO: zero supervisors; other active employees: 1..*; inactive employee policy pending |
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

The normalized logical target contains 12 tables, 68 attributes and 16 foreign-key relationships: `countries`, `categories`, `customers`, `employees`, `suppliers`, `products`, `shippers`, `orders`, `order_details`, `employee_supervisors`, `product_suppliers`, and `order_shippers`. The conceptual model contains nine entities and 13 relationships. See [conceptual model](diagrams/conceptual-data-model.drawio) and [logical model](diagrams/logical-data-model.drawio).

The six identifying relationships belong to the three composite-key association tables; the remaining ten are non-identifying. The following cardinalities apply to the associative tables after resolving the conceptual many-to-many relationships:

| Parent entity | Association table / role | Parent records per association | Associations per parent |
| --- | --- | --- | --- |
| `employees` | `employee_supervisors.employee_id` | 1 | 0..* (conditional minimum under BR-010) |
| `employees` | `employee_supervisors.supervisor_id` | 1 | 0..* |
| `products` | `product_suppliers.product_id` | 1 | 1..* |
| `suppliers` | `product_suppliers.supplier_id` | 1 | 1..* |
| `orders` | `order_shippers.order_id` | 1 | 1..* |
| `shippers` | `order_shippers.shipper_id` | 1 | 0..* |

The normalized model includes order-level delivery attributes, a separate transaction unit price in order lines, `termination_date` for employees, and `is_discontinued` for products. Active employment is derived rather than stored (NR-001). Attribute-level domains, nullability and uniqueness are documented in the [Data Dictionary](data-dictionary.md). The [Normalization Review](normalization-review.md) evaluates the 12 relations against 1NF, 2NF and 3NF. HF-33 specifies PostgreSQL types, default and identity properties, 11 baseline check conditions, referential actions and indexing candidates. See [Physical Design](physical-design.md) for the implementation details and outstanding validation strategies.

## 11. Questionnaire traceability

All 37 original responses are retained here. Q07 and Q20 are explicitly superseded by later decisions; Q34 is refined by HF-32 (NR-001) without changing its original answer. Historical answers must be interpreted using the current rules. Interpretations marked for clarification are not treated as additional approved requirements.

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

Resolved policy decisions and adopted modeling assumptions are distinguished from unresolved operational requirements. Open items must be addressed or explicitly deferred before the relevant physical implementation and tests.

| ID | Topic | Status | Resolution / next decision |
| --- | --- | --- | --- |
| OD-001 | CEO and reporting hierarchy | Resolved | CEO has no supervisor; every other active employee has at least one direct supervisor; self-supervision and direct or indirect cycles are prohibited. See OD-007 and OD-009 for lifecycle and identification details. |
| OD-002 | Zero quantities | Resolved | Only positive whole-number order-line quantities are valid. |
| OD-003 | Minimum participation and lifecycle | Strategy specified; operational details open | Validate final state of an atomic business operation. Confirm category/supplier creation with a first product, permitted reclassification/removal and concurrent validation. |
| OD-004 | Multi-carrier semantics | Baseline adopted; operational details open | The current model uses carrier assignments and order-level dispatch date and freight total. Confirm dispatch semantics, including the treatment of partial dispatches, before implementation. |
| OD-005 | Inventory accounting | Open | Define when stock is reserved or deducted, how repeated-line quantities are aggregated, and how cancellation or deletion releases stock. Prevent concurrent over-allocation. |
| OD-006 | Price and discount boundaries | Physical representation specified; operational details open | Positive finite prices, inclusive 0 to 100 percentage points, NUMERIC(12,2) for monetary values and NUMERIC(5,2) for discounts. Confirm currency, rounding, input-scale handling and historical corrections. |
| OD-007 | Record lifecycle | Partially resolved | NR-001 defines effective termination as the sole cause of inactivity. HF-33 specifies RESTRICT and CASCADE actions. Confirm rehire and assignment eligibility, future-date validation, order deletion and cancellation, supplier removal, former supervisor handling and association retention. |
| OD-008 | Reference data and required attributes | Partially resolved | ISO alpha-3 format and VARCHAR(3) are specified; packaging, phone and postal codes use TEXT. Country references are mandatory. Confirm reference loading, text and name comparison, date validity/edge cases, and postal code optionality for international delivery. |
| OD-009 | CEO identification | Open | Specify how the CEO role is identified unambiguously and how the intended single active top-level role is maintained, including succession and initial data population. |

## 13. Acceptance and validation scenarios

The scenarios below describe expected business behavior; they are not executed database tests. Proposed or ambiguous outcomes must be confirmed before test implementation.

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
| Register a duplicate country code, country name or category name. | Reject under the adopted logical-model baseline; name comparison semantics remain open. | BR-060 to BR-061 |
| Persist an empty category or supplier. | Reject under the confirmed minimum-participation rule; exact transaction semantics pending. | BR-014, BR-016 |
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
| Delete an order whose deletion is permitted. | Remove order lines and carrier assignments atomically; release stock according to the agreed allocation policy. | BR-057 to BR-058 |

## 14. Physical-design handoff

HF-33 retains all 61 rule identifiers and the 37 original questionnaire responses. The physical specification establishes the normalized schema, identifies constraints and records the proposed mechanisms for rules that require cross-row or transactional validation.

The final database model review must address open decisions before the corresponding implementation and tests. In particular, minimum participation, reporting-graph validation, stock allocation and conditional deletion require more than foreign keys alone. The acceptance scenarios in Section 13 have not been executed.

See [Physical Design](physical-design.md) for constraint names, all referential actions and indexing candidates, and [Data Dictionary](data-dictionary.md) for all column specifications.
