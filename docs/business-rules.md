# Business Rules

**Project:** Hungry Foods – ERP Database  
**Epic:** Database Modeling  
**Task:** Define business rules and requirements  
**Status:** Draft for review — 37 questionnaire answers recorded

## 1. Purpose and rule status

This document defines the expected behavior of the Hungry Foods transactional database. It complements [Project Requirements](requirements.md) and builds upon [Source ERP Model Analysis](source-model-analysis.md).

Rules are expressed in business terms. Implementation hints and candidate entity names are not final physical design decisions. No SQL implementation is included.

| Status | Meaning |
| --- | --- |
| Confirmed | Explicitly selected in the questionnaire or earlier project discussion. |
| Baseline | Established or recommended in the preceding requirements discussion; retained for review without claiming a new explicit approval. |
| Clarify | The response is recorded, but its precise operational interpretation or consistency with another rule requires confirmation. |
| Proposed | A suggested default or derived design rule that has not yet been approved. |

The latest questionnaire supersedes the earlier proposals of one supplier per product, one product line per order-product pair, a single supervisor per employee, and a single shipping company per order. The previous nullable top-level manager approach must be reconciled with the newly stated CEO self-supervision exception.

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
| BR-010 | Only the CEO may supervise themselves; other employees must not do so. Whether the CEO should actually have a self-reference or no supervisor remains to be clarified. | Q07; earlier top-level null decision | Clarify |
| BR-011 | An employee's hiring date must not precede their birth date. | Q08 | Confirmed |
| BR-012 | An employee must be at least 16 years old on the hiring date. | Q09 | Confirmed |

The age rule is a fictional business requirement, evaluated at hiring rather than using the employee's current age. It does not establish employment-law compliance.

Multiple direct supervisors imply a many-to-many self-relationship among employees rather than a single `manager_id` attribute. A candidate association entity is `employee_supervisors`. Duplicate reporting associations should be prevented. Prohibiting indirect reporting cycles and defining the CEO as the unique root are proposed policies, not yet confirmed. If the CEO self-link is retained, it must be treated as an explicit exception to any acyclic reporting rule.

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

The product-supplier relationship is many-to-many. A candidate association entity is `product_suppliers`. Each pair should represent one sourcing association unless future requirements introduce supplier-specific contracts, prices, or effective dates.

BR-014 and BR-016 impose minimum participation in the reverse direction: a category and a supplier must each have at least one product. These rules are stronger than ordinary foreign-key requirements. Proposed operational interpretation: a new category or supplier and its first product association are established atomically, and no committed state may contain an unassociated category or supplier. Removing or reassigning the last associated product must be rejected unless the same operation removes the otherwise valid-to-delete parent or restores its minimum participation. Confirm this interpretation before finalizing the lifecycle design.

## 5. Orders, order lines, pricing, and inventory allocation

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-022 | Orders and products have a many-to-many relationship. | Prior discussion; Q19 | Baseline |
| BR-023 | An order must contain at least one order line; empty orders are not allowed. | Q18 | Confirmed |
| BR-024 | The same product may appear on multiple lines of a single order. | Q19 | Confirmed |
| BR-025 | Each order line belongs to one order and refers to one product. | Prior analysis | Baseline |
| BR-026 | Quantity represents the number of units of the product on an individual order line. | Prior discussion | Baseline |
| BR-027 | Quantities are whole numbers; negative quantities are prohibited and zero is permitted by the questionnaire. The purpose of zero-quantity lines requires clarification. | Q20–Q21 | Clarify |
| BR-028 | Discounts are percentage-based rather than fixed monetary amounts. | Q22 | Confirmed |
| BR-029 | A discount of 100% is permitted. | Q23 | Confirmed |
| BR-030 | The transaction unit price may differ from the current catalog unit price. | Q24 | Confirmed |
| BR-031 | The allowed discount range is from 0% to 100%, inclusive. Negative discounts or discounts greater than 100% are not permitted under the proposed interpretation. | Q22–Q23 | Proposed |
| BR-032 | The unit price and discount agreed for each sale are recorded independently of future catalog price changes. | Prior requirements | Baseline |
| BR-033 | A 100% discount may result in a zero net line amount even though the catalog price must remain positive. Whether the transaction unit price itself may be zero remains open. | Q15, Q23–Q24 | Clarify |
| BR-034 | The quantity ordered for a product must not exceed its available stock. Quantities from repeated lines of the same product must be evaluated together. | Q25, Q19 | Confirmed |
| BR-035 | An order and its required lines should be created atomically so that no empty order becomes a valid committed record. | Q18 | Proposed |
| BR-036 | Concurrent orders must not allocate the same available units beyond stock availability; the exact reservation, deduction, cancellation, and release policy remains open. | Q16, Q25 | Proposed |

### 5.1. Data grain and repeated products

The recommended target design retains `orders` at one row per order and `order_details` at one row per individual order line. This preserves order-level information independently of its products and allows each line to carry its own quantity, transaction unit price, and discount.

Because repeated products are explicitly allowed, the pair (`order_id`, `product_id`) cannot uniquely identify an order line. A candidate solution is a surrogate `order_detail_id`; another valid option is an order-specific line number combined with `order_id`. Do not impose uniqueness on the order-product pair. Final key selection belongs to logical modeling.

Example of a valid repeated-product structure, subject to sufficient stock:

| Order | Line | Product | Quantity | Transaction unit price | Discount |
| --- | --- | --- | ---: | ---: | ---: |
| 1001 | 1 | Coffee | 2 | 15.00 | 0% |
| 1001 | 2 | Coffee | 3 | 15.00 | 10% |
| 1001 | 3 | Rice | 4 | 10.00 | 0% |

The total requested coffee quantity is five units. If only four units are available, the order must be rejected or adjusted before acceptance; validating each coffee line in isolation would incorrectly allow the order.

### 5.2. Zero quantity and order validity

Q20 was answered `somente 0` in response to whether quantity may be zero or negative. This is recorded as allowing zero but not negative quantities, not as requiring every quantity to be zero.

A zero-quantity line does not represent an actual unit sold. The current response would permit an order with one or more zero-quantity lines unless an additional rule prohibits it. Recommended resolution: require each actual sale line to have at least one unit. If zero is intentionally used for placeholders, define their purpose and require at least one positive-quantity line for a valid order. Neither alternative is silently adopted as a confirmed rule.

### 5.3. Historical amounts

A proposed reporting formula is quantity multiplied by transaction unit price, reduced by the line's percentage discount. Freight is separate from the line amount. Currency, rounding stage, precision, taxes, and any price-correction policy are not yet defined. Percentage storage as 0–100 or 0–1 is a physical design choice.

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
| BR-048 | Whether dispatch dates and freight belong to the whole order, each carrier assignment, or individual shipments must be established. | Q27; prior source analysis | Clarify |

Orders and shipping companies now have a many-to-many relationship. A candidate association entity is `order_shippers`. This would permit several carriers without duplicating order-level information. It does not, by itself, represent separate dispatch events or parcel tracking.

For a small first release, one proposed interpretation is a single overall dispatch date and total freight on the order, with carrier assignments stored separately. If carriers dispatch different portions on different dates or charge separate freight amounts, an explicit shipment concept may be required instead. Do not select the final design until these semantics are clarified.

## 7. Shared geographic data and reporting

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-049 | An employee country reference, when provided, must identify an existing country. | Source analysis | Baseline |
| BR-050 | A shipping company country reference, when provided, must identify an existing country. | Source analysis | Baseline |
| BR-051 | Historical sales calculations must use order-line transaction prices and discounts, not current catalog prices. | Prior discussion | Baseline |

Country codes and optionality for employee and shipping company country references remain to be defined. Country references alone do not provide a complete tax or freight calculation system.

## 8. Record lifecycle and historical preservation

| ID | Business rule | Source | Status |
| --- | --- | --- | --- |
| BR-052 | A product associated with historical orders must not be deleted. | Q32 | Confirmed |
| BR-053 | A customer who has placed an order must not be deleted. | Q33 | Confirmed |
| BR-054 | An employee who leaves the company is marked inactive rather than deleted. | Q34 | Confirmed |
| BR-055 | A category with associated products must not be deleted. | Q35 | Confirmed |
| BR-056 | An order that has already been dispatched must not be deleted. | Q36 | Confirmed |
| BR-057 | When an order is eligible for deletion, all its associated order lines must be deleted with it. | Q37 | Confirmed |
| BR-058 | Carrier assignments of an eligible deleted order should also be removed, and any reserved stock should be released according to the eventual stock policy. | Q37; Q25–Q27 | Proposed |

The questionnaire does not explicitly define when an undispatched order is eligible for deletion, whether cancellation is a separate state, or how other historical relationships behave. Do not infer that every undispatched order can be removed without further validation.

The rules for categories create an important lifecycle implication: a category cannot remain empty (BR-014), yet a populated category cannot be deleted (BR-055). A proposed permitted operation is to reassign all its products and remove the now-unassociated category within one atomic business operation. Confirm that this is acceptable, or document that categories are effectively retained permanently. The equivalent supplier lifecycle and historical sourcing retention are still open.

## 9. Preliminary relationship cardinalities

These are business multiplicities, not final DDL. `0..*` means zero or many, `1..*` means one or many, `1` means exactly one, and `0..1` means zero or one. A minimum child count may require validation beyond a foreign key.

| Relationship | Number of right-side records per left-side record | Number of left-side records per right-side record | Status / note |
| --- | --- | --- | --- |
| Customer → Order | 0..* | 1 | Q01; baseline order ownership |
| Country → Customer | 0..* | 1 | Q04 |
| Country → Employee | 0..* | 0..1 or 1 | Employee-country mandatory status open |
| Country → Shipping company | 0..* | 0..1 or 1 | Shipping-country mandatory status open |
| Country → Order (destination) | 0..* | 1 | Baseline |
| Employee → Order | 0..* | 1 | Q05 |
| Employee (supervisor) → Employee (report) | 0..* | 0..* or 1..* for non-root employees | Multiple supervisors confirmed; minimum and CEO policy open |
| Category → Product | 1..* | 1 | Q10, Q12 |
| Supplier → Product | 1..* | 1..* | Q11, Q13; product supplier mandatory in prior requirements |
| Order → Order line | 1..* | 1 | Q18 |
| Product → Order line | 0..* | 1 | Q19; baseline line ownership |
| Shipping company → Order | 0..* | 1..* | Q26, Q27 |

## 10. Preliminary design implications

| Requirement change | Design implication |
| --- | --- |
| Multiple suppliers per product | Introduce a product-supplier associative entity rather than a single supplier reference in the product record. |
| Multiple direct supervisors | Introduce a self-referencing employee association rather than a single manager column. |
| Repeated products in an order | Use independent line identity or an order-specific line number; do not make order-product pairs unique. |
| Multiple shipping companies | Introduce order-carrier associations or shipment entities, depending on dispatch semantics. |
| Mandatory related records on both sides | Plan atomic creation and cross-record validation of minimum cardinality. |
| Stock checks with repeated products | Validate total quantities by product and protect allocation against concurrent orders. |
| Historical preservation | Separate catalog and transaction facts, retain referenced historical entities, and evaluate deletion restrictions. |

Under the simple carrier-assignment option, the preliminary target has twelve entities: the original eight, `suppliers`, `product_suppliers`, `employee_supervisors`, and `order_shippers`. This count assumes that no additional shipment or stock movement entity is introduced. The names, keys, attributes, and final count are provisional.

## 11. Questionnaire traceability

All 37 responses are recorded here. Interpretations marked for clarification are not treated as additional approved requirements.

| Question | Answer | Recorded meaning | Rule(s) |
| --- | --- | --- | --- |
| Q01 | Yes | Customers may exist without orders. | BR-001 |
| Q02 | Yes | Duplicate customer names allowed. | BR-003 |
| Q03 | Yes | Customer phone required. | BR-005 |
| Q04 | Yes | Customer country required. | BR-004 |
| Q05 | Yes | Responsible employee required. | BR-008 |
| Q06 | Yes | Multiple direct supervisors allowed. | BR-009 |
| Q07 | Yes (CEO only) | Self-supervision allowed only for CEO; representation requires clarification. | BR-010 |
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
| Q20 | Zero only (`somente 0`) | Zero permitted, negative prohibited; operational purpose open. | BR-027 |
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
| Q34 | Mark inactive only | Former employees retained. | BR-054 |
| Q35 | No | Populated categories cannot be deleted. | BR-055 |
| Q36 | No | Dispatched orders cannot be deleted. | BR-056 |
| Q37 | Yes | Delete lines with an eligible deleted order. | BR-057 |

## 12. Outstanding decisions and recommended defaults

The following issues should be reviewed before the relevant target model is finalized. Recommendations are suggestions, not questionnaire approvals.

| ID | Topic | Recommended resolution / next decision |
| --- | --- | --- |
| OD-001 | CEO and reporting hierarchy | Prefer a CEO with no supervisor (no association row), prevent self-supervision for other employees and indirect reporting cycles; confirm whether the CEO exception must be represented as an actual self-link. Decide whether every non-CEO needs at least one supervisor and how many top-level employees are allowed. |
| OD-002 | Zero quantities | Prefer positive integer quantities for actual order lines. If zero is intentional, define placeholder semantics and whether a valid order requires at least one positive line. |
| OD-003 | Minimum participation and lifecycle | Enforce minimum child counts at the end of an atomic business operation. Confirm whether category/supplier creation with a first product and atomic reclassification/removal are permitted. |
| OD-004 | Multi-carrier semantics | Prefer simple carrier assignments and one order-level dispatch date and freight total unless separate shipments, partial dispatches, or per-carrier freight are required. |
| OD-005 | Inventory accounting | Define when stock is reserved or deducted, how repeated-line quantities are aggregated, and how cancellation or deletion releases stock. Prevent concurrent over-allocation. |
| OD-006 | Price and discount boundaries | Confirm positive transaction unit price, inclusive 0–100% discount range, currency, rounding, and historical correction rules. |
| OD-007 | Record lifecycle | Define deletion eligibility for undispatched orders, cancellation behavior, supplier removal, former supervisor handling, inactive employee assignment, and treatment of historical associations. |
| OD-008 | Reference data and required attributes | Define country code format, mandatory employee/carrier country references, supplier contact fields, packaging semantics, and other attribute-level optionality during logical modeling. |

## 13. Acceptance and validation scenarios

The scenarios below describe expected business behavior; they are not executed database tests. Proposed or ambiguous outcomes must be confirmed before test implementation.

| Scenario | Expected result | Rule(s) |
| --- | --- | --- |
| Register a customer without orders but with a phone and valid country. | Accept. | BR-001, BR-004–005 |
| Register a customer without a phone or with an unknown country. | Reject. | BR-004–005 |
| Assign two direct supervisors to an employee. | Accept, subject to hierarchy policy. | BR-009 |
| Assign an employee other than the CEO as their own supervisor. | Reject. | BR-010 |
| Hire an employee before their sixteenth birthday. | Reject. | BR-012 |
| Assign a product to two suppliers. | Accept. | BR-015 |
| Persist an empty category or supplier. | Reject under the confirmed minimum-participation rule; exact transaction semantics pending. | BR-014, BR-016 |
| Register a product with catalog price zero or negative stock. | Reject. | BR-018–019 |
| Sell a discontinued product with sufficient stock. | Accept. | BR-020–021 |
| Persist an empty order. | Reject. | BR-023 |
| Register two lines for the same product. | Accept when stock and other rules are satisfied. | BR-024, BR-034 |
| Register fractional or negative quantity. | Reject. | BR-027 |
| Register a zero-quantity line. | Questionnaire permits it; final validation outcome pending clarification. | BR-027 |
| Apply a discount of 100%. | Accept. | BR-029 |
| Change the catalog price after a sale. | Historical transaction price remains unchanged. | BR-032, BR-051 |
| Request two lines of 3 units each when only 5 units are available. | Reject or adjust before acceptance. | BR-034 |
| Assign no carrier to an order. | Reject as a valid persisted order. | BR-041 |
| Assign two carriers to one order. | Accept. | BR-042 |
| Register zero freight or a destination in another valid country. | Accept. | BR-043, BR-047 |
| Register negative freight or dispatch before the order date. | Reject. | BR-044, BR-046 |
| Delete a product or customer referenced by historical orders. | Reject. | BR-052–053 |
| Record an employee's departure. | Mark inactive and retain the record. | BR-054 |
| Delete a populated category. | Reject. | BR-055 |
| Delete an already dispatched order. | Reject. | BR-056 |
| Delete an order whose deletion is permitted. | Remove all related order lines. | BR-057 |

## 14. Review and next steps

The business rules and all questionnaire responses are documented. The unresolved decisions above must be confirmed or explicitly deferred before declaring the relevant modeling requirements final. The next task, **Design conceptual data model**, should represent the agreed domain and its multiplicities without prematurely fixing PostgreSQL-specific types and constraints. Logical and physical modeling will resolve implementation strategies, and the later test task will validate actual database behavior.
