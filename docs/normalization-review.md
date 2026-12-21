# Database Normalization Review

**Project:** Hungry Foods - ERP Database  
**Epic:** Database Modeling  
**Task:** HF-32 - Review database normalization  
**Target:** Third Normal Form (3NF)  
**Status:** HF-32 completed; updated normalization assessment for HF-35

## 1. Purpose and scope

This document reviews the 12 relational entities defined during logical modeling. It identifies candidate keys and functional dependencies, evaluates First, Second and Third Normal Form, investigates potential data anomalies, and records the approved structural refinement before physical database design.

The review is based on the [Business Rules](business-rules.md), [Data Dictionary](data-dictionary.md), [Logical Data Model](diagrams/logical-data-model.drawio), [Conceptual Data Model](diagrams/conceptual-data-model.drawio), and [Project Conventions](conventions.md).

The HF-32 reviewed baseline contained 12 tables and 69 attributes. Removing one derived employee-status attribute (NR-001) produced the approved 68-attribute target. HF-35 later added is_ceo and cancel_date, bringing the current model to 70 attributes without changing entities, keys or relationships. Section 12 records the follow-up assessment; the original HF-32 counts remain for traceability.

This is a design-level assessment, not an executed database test. Conclusions are conditional on the documented business semantics and candidate keys. The normalization analysis concerns logical dependencies. Current PostgreSQL types, constraints and indexes are specified separately in [Physical Design](physical-design.md) and [Implementation Decisions](implementation-decisions.md).

## 2. Review methodology

For each relation:

1. Establish its data grain and candidate keys.
2. Identify functional dependencies supported by business rules or explicit design assumptions.
3. Challenge possible dependencies using counterexamples permitted by the business domain.
4. Evaluate 1NF, 2NF and 3NF, including partial and transitive dependencies.
5. Identify anomalies and distinguish unnecessary redundancy from historical facts or separate business concepts.
6. Recommend a structural change only when justified by the identified dependency or inconsistency.

A functional dependency cannot be established merely because it holds in a small sample of records. A valid counterexample is sufficient to disprove a proposed dependency. The assessment covers the dependencies established for the current scope, rather than every possible future requirement.

### 2.1. Terminology and evaluation criteria

| Concept | Definition / criterion |
| --- | --- |
| Functional dependency (FD) | `X → Y`: any two valid tuples that agree on X must agree on Y. |
| Candidate key | A minimal superkey: a set of attributes that uniquely identifies a tuple and contains no unnecessary attributes. |
| Superkey | A set of attributes that uniquely identifies a tuple, possibly with redundant attributes. |
| Prime attribute | An attribute belonging to at least one candidate key. |
| Trivial dependency | `X → Y` where Y is a subset of X. |
| Partial dependency | A dependency on a proper subset of a candidate key. Partial dependencies of non-prime attributes violate 2NF. |
| Transitive dependency | An indirect dependency through another determinant. It does not necessarily violate 3NF. |
| 1NF | Attributes represent individual values in their logical domains; no repeating groups or embedded collections of independent business facts. |
| 2NF | The relation satisfies 1NF and every non-prime attribute is fully functionally dependent on every candidate key. |
| 3NF | For every non-trivial FD `X → A`, X is a superkey or A is a prime attribute. |

The notation `X → {A, B}` abbreviates `X → A` and `X → B`. Each set shown in the candidate-key column is one candidate key; separate sets denote independent keys. The dependency inventory lists the relevant non-trivial dependencies, rather than enumerating all dependencies implied by augmentation and transitivity.

Atomicity is assessed relative to the logical domains. An address, phone number or packaging description can be a single value without requiring decomposition into every possible component. Optional attributes are allowed in the practical SQL-oriented logical model; nullable-value semantics must be considered separately when enforcing constraints. Uniqueness is a key property, not a requirement that every attribute value be distinct under 1NF.

## 3. Summary of results

| Classification | Relation | 1NF | 2NF | 3NF - baseline | 3NF - HF-32 target |
| --- | --- | :---: | :---: | :---: | :---: |
| Reference Data | `countries` | Pass | Pass | Pass | Pass |
| Reference Data | `categories` | Pass | Pass | Pass | Pass |
| Master Data | `customers` | Pass | Pass | Pass | Pass |
| Master Data | `employees` | Pass | Pass | Conditional | Pass after NR-001 |
| Master Data | `shippers` | Pass | Pass | Pass | Pass |
| Master Data | `suppliers` | Pass | Pass | Pass | Pass |
| Master Data | `products` | Pass | Pass | Pass | Pass |
| Transactional Data | `orders` | Pass | Pass | Pass | Pass |
| Transactional Data | `order_details` | Pass | Pass | Pass | Pass |
| Associative Entity | `employee_supervisors` | Pass | Pass | Pass | Pass |
| Associative Entity | `product_suppliers` | Pass | Pass | Pass | Pass |
| Associative Entity | `order_shippers` | Pass | Pass | Pass | Pass |
| **Total** | **12 relations** | **12/12** | **12/12** | **11 pass; 1 conditional** | **12/12 after refinement** |

All passes are relative to the documented dependency set. The HF-32 target assessment is a design-level conclusion about the approved logical dependencies. The HF-35 follow-up in Section 12 confirms that the additional facts do not introduce a new normalization problem.

## 4. Reference Data

### 4.1. `countries`

**Data grain:** One country or territory in the reference catalog.  
**Candidate keys:** `{country_code}`, `{country_name}`.  
**Primary key:** `country_code`.  
**Business-rule basis:** BR-060; OD-008.

Relevant functional dependencies:

```text
country_code → country_name
country_name → country_code
```

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | Both candidate keys are single attributes. |
| Transitive dependencies | None violating 3NF | Both attributes are candidate keys. |
| 1NF | Pass | The code and name are individual values, not collections. |
| 2NF | Pass | No non-prime attributes or partial dependencies exist. |
| 3NF | Pass | Both non-trivial determinants are candidate keys. |

**Finding / improvement:** None required. The uniqueness of the canonical country name is an adopted business rule, not an assumption that every real-world country name is universally unambiguous. The original HF-32 review left code and name comparison details open; HF-35 adopts ISO alpha-3 codes and uniqueness of trimmed, case-normalized names under OD-008.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 4.2. `categories`

**Data grain:** One product category.  
**Candidate keys:** `{category_id}`, `{category_name}`.  
**Primary key:** `category_id`.  
**Business-rule basis:** BR-013, BR-014, BR-055, BR-061.

Relevant functional dependencies:

```text
category_id   → {category_name, description}
category_name → {category_id, description}
```

The optional description is not a candidate key: different categories may share the same description. Therefore, `description → category_id` is not established. The dependency `category_name → category_id` is valid but is not a partial dependency; the two candidate keys are independent single-attribute keys. A chain through `category_name` is harmless because that determinant is itself a candidate key.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | Both candidate keys are single attributes. |
| Transitive dependencies | None violating 3NF | Dependencies through category_name have a superkey as determinant. |
| 1NF | Pass | Each attribute represents one code, name or description. |
| 2NF | Pass | No non-prime attribute depends on a proper subset of a candidate key. |
| 3NF | Pass | All established non-trivial determinants are candidate keys. |

**Finding / improvement:** None required. Minimum product participation and category removal are lifecycle constraints, not normalization violations (OD-003).

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

## 5. Master Data

### 5.1. `customers`

**Data grain:** One registered customer.  
**Candidate and primary key:** `{customer_id}`.  
**Business-rule basis:** BR-001-006, BR-037-039, BR-053; OD-008.

Relevant functional dependencies:

```text
customer_id → {customer_name, contact_name, contact_title,
               phone, address, city, region, country_code,
               postal_code}
```

The following hypotheses were investigated:

| Hypothesis | Assessment |
| --- | --- |
| `customer_name → customer_id` | Invalid: duplicate customer names are allowed. |
| `phone → customer_id` | Not established: telephone numbers are not required to be unique. |
| `postal_code → address` | Invalid in the current domain: multiple street addresses can share a postal code. |
| `postal_code → city, region` | Not established across the international geographic scope. |
| `{country_code, postal_code} → {city, region}` | Not established; would require a reliable geographic reference and an explicit business rule. |

If the last dependency were guaranteed, a chain from `customer_id` through the country/postal-code pair to city and region could justify a separate postal-code reference relation. No such dependency is assumed in the present design. Multiple customers sharing a city, region or address does not by itself establish a functional dependency or violate 1NF.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | None confirmed | Geographic dependencies are not guaranteed by the current rules. |
| 1NF | Pass | Each customer record stores individual contact and address values. |
| 2NF | Pass | There is no partial dependency on the single-attribute key. |
| 3NF | Pass | The established non-trivial determinant is customer_id, a candidate key. |

**Finding / improvement:** No confirmed normalization violation. Do not introduce a `postal_codes` table without establishing the geographic dependency. Retain the customer address and contact structure; geographic standardization remains a potential future refinement.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 5.2. `employees`

**Data grain:** One registered employee.  
**Candidate and primary key:** `{employee_id}`.  
**Business-rule basis:** BR-007-012, BR-049, BR-054; OD-007, OD-009.

Relevant functional dependencies in the reviewed baseline:

```text
employee_id → {first_name, last_name, job_title, birth_date,
               hire_date, termination_date, is_active, address,
               city, region, country_code, postal_code,
               phone, phone_extension}
```

| Hypothesis | Assessment |
| --- | --- |
| `phone_extension → phone` | Not established: the same extension can exist in different telephone systems. |
| `phone → phone_extension` | Not established: a telephone number can serve multiple extensions. |
| `is_active → termination_date` | Invalid: different inactive employees can have different termination dates. |
| `termination_date → is_active` | Conditional: status is derivable from effective termination if departure is the only cause of inactivity. |

A telephone extension is related to a telephone number semantically, but this does not prove a functional dependency. The same reasoning used for customer geographic attributes applies to employee address components. No separate `employee_details` relation is justified by these hypotheses.

The employment-status issue is different. If an employee is active precisely when no effective termination date exists, storing both the date and a status flag duplicates one business fact. At the business-semantic level, the dependency can be represented as:

```text
employee_id → termination_date → is_active
```

The second arrow is a conditional derivation, not a claim that SQL NULL is an ordinary value in classical relational theory. Under the approved employment policy, the presence or absence of an effective termination date determines the Boolean status. The corresponding non-key determination and update anomaly motivate removing the stored status. If temporary inactivity or scheduled terminations were supported, a different model could legitimately retain additional employment-state information.

| Review criterion | Baseline result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | Conditional | Status is derivable under the effective-termination policy. |
| 1NF | Pass | All attributes represent individual logical values. |
| 2NF | Pass | No partial dependencies exist. |
| 3NF | Conditional | The relationship between the two employment-state attributes required a business-rule decision. |

**Finding NR-001 (approved):** Remove `is_active` from the stored relation and derive employment status from `termination_date`. Section 9 specifies the policy and implementation handoff.

Relevant functional dependencies in the approved target:

```text
employee_id → {first_name, last_name, job_title, birth_date,
               hire_date, termination_date, address, city,
               region, country_code, postal_code, phone,
               phone_extension}
```

The target has 14 attributes. It satisfies 1NF and 2NF for the same reasons as the baseline. Under the documented target dependencies, every established non-trivial determinant is the candidate key and the redundant status is no longer stored. No new table, foreign key or cardinality change is necessary.

**Final assessment:** Approved target is 3NF compliant under the documented dependencies, NR-001 has been incorporated into the current model; see the HF-35 follow-up for the independent is_ceo role flag.

### 5.3. `shippers`

**Data grain:** One shipping company.  
**Candidate and primary key:** `{shipper_id}`.  
**Business-rule basis:** BR-040-042, BR-050.

Relevant functional dependencies:

```text
shipper_id → {shipper_name, country_code, phone}
```

Neither the shipping-company name nor the phone number is established as unique. Shared names or telephone numbers are permitted by the current model. A country can have several shipping companies. Dependencies such as `shipper_name → phone`, `phone → shipper_name` or `country_code → shipper_name` are therefore not guaranteed.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | None confirmed | No non-key determinant has been established. |
| 1NF | Pass | Each attribute has an individual value; order assignments are stored separately. |
| 2NF | Pass | No partial dependencies exist. |
| 3NF | Pass | The established non-trivial determinant is shipper_id, a candidate key. |

**Finding / improvement:** None required. No new registration or contact relation is justified by the current dependencies.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 5.4. `suppliers`

**Data grain:** One supplier.  
**Candidate and primary key:** `{supplier_id}`.  
**Business-rule basis:** BR-015-016, BR-059; OD-003, OD-007.

Relevant functional dependencies:

```text
supplier_id → {supplier_name, country_code, phone}
```

Supplier names and telephone numbers are not established as unique. A country can have several suppliers. Neither `supplier_name → country_code` nor `phone → supplier_id` is guaranteed. The many-to-many product relationship is represented by `product_suppliers`, not by a list of products in the supplier record.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | None confirmed | No non-key determinant has been established. |
| 1NF | Pass | Registration attributes are individual values; product associations are separate records. |
| 2NF | Pass | No partial dependencies exist. |
| 3NF | Pass | The established non-trivial determinant is supplier_id, a candidate key. |

**Finding / improvement:** None required. Minimum product participation and supplier removal require separate lifecycle validation.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 5.5. `products`

**Data grain:** One registered product.  
**Candidate and primary key:** `{product_id}`.  
**Business-rule basis:** BR-013, BR-015, BR-017-021, BR-034, BR-051-052; OD-005, OD-008.

Relevant functional dependencies:

```text
product_id → {product_name, category_id, unit_price,
              units_in_stock, quantity_per_unit, is_discontinued}
```

| Hypothesis | Assessment |
| --- | --- |
| `product_name → product_id` | Invalid: duplicate product names are allowed. |
| `category_id → unit_price` | Invalid: products in the same category can have different prices. |
| `quantity_per_unit → units_in_stock` | Invalid: products with identical packaging can have different available quantities. |
| `is_discontinued → units_in_stock` | Invalid: discontinued products may have stock or no stock. |
| `units_in_stock → is_discontinued` | Invalid: a product with zero stock is not necessarily discontinued. |

Category names and supplier registration data are not duplicated in the product relation. The catalog price and transaction price are different facts. `units_in_stock` represents the current available balance in the existing model; an inventory movement ledger has not been defined. Maintaining a balance is not, by itself, a violation of 3NF in this relation.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | None confirmed | Price, packaging, inventory and discontinuation status do not determine one another under the current rules. |
| 1NF | Pass | Each attribute has an individual logical value; supplier associations are separate records. |
| 2NF | Pass | No partial dependencies exist. |
| 3NF | Pass | The established non-trivial determinant is product_id, a candidate key. |

**Finding / improvement:** No confirmed normalization violation. Inventory accounting is not a normalization issue. HF-35 defines stock deduction at acceptance, net adjustments for pending orders, and restoration on cancellation or eligible deletion; concurrency enforcement remains implementation work. Introduce an inventory movement relation only if future auditability or stock-history requirements justify it.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

## 6. Transactional Data

### 6.1. `orders`

**Data grain:** One customer order.  
**Candidate and primary key:** `{order_id}`.  
**Business-rule basis:** BR-001-002, BR-006-008, BR-023, BR-037-048, BR-056-058; OD-004, OD-007, OD-008.

Relevant functional dependencies:

```text
order_id → {customer_id, employee_id, order_date, ship_date,
            freight_cost, delivery_recipient, delivery_address,
            delivery_country_code, delivery_city, delivery_region,
            delivery_postal_code}
```

| Hypothesis | Assessment |
| --- | --- |
| `customer_id → delivery_address` | Invalid: a customer may request delivery to different addresses. |
| `customer_id → delivery_recipient` | Not guaranteed: recipients can vary between orders. |
| `employee_id → customer_id` | Invalid: an employee can be responsible for orders from different customers. |
| `order_date → ship_date` | Invalid: orders placed on the same date can be dispatched on different dates. |
| `delivery_postal_code → delivery_city` | Not established across the international geographic scope. |
| `{delivery_country_code, delivery_postal_code} → {delivery_city, delivery_region}` | Not established; the same limitation applies as for customer postal addresses. |

Delivery destination attributes represent the destination recorded for an individual order. They do not represent the customer's current registered address. A change in the latter must not retroactively change historical orders (BR-006, BR-037-039). This is intentional preservation of a distinct fact, rather than duplication of the same current fact.

Product lines and carrier assignments are represented by separate relations. Freight and dispatch date remain order-level facts under the adopted multi-carrier baseline (BR-048); the model does not represent individual shipments or partial dispatch events.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | None confirmed | Neither customer registration nor postal-code data is established as a determinant of delivery facts. |
| 1NF | Pass | All attributes are individual values; repeating products and carriers are modeled separately. |
| 2NF | Pass | No partial dependencies exist. |
| 3NF | Pass | The established non-trivial determinant is order_id, a candidate key. |

**Finding / improvement:** None required for normalization. Geographic standardization and lifecycle enforcement are separate concerns. HF-35 selects full-order dispatch and adds an independent order-level cancellation date; see Section 12. Do not replace the delivery snapshot with a reference to the customer's mutable current address.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 6.2. `order_details`

**Data grain:** One individual order line.  
**Candidate and primary key:** `{order_detail_id}`.  
**Business-rule basis:** BR-022-036, BR-051, BR-057; OD-005, OD-006.

Relevant functional dependencies:

```text
order_detail_id → {order_id, product_id, unit_price,
                   discount_percentage, quantity}
```

| Hypothesis | Assessment |
| --- | --- |
| `product_id → unit_price` | Invalid within order_details: transaction prices can differ across sales and from the catalog price. |
| `product_id → discount_percentage` | Not guaranteed: discounts can vary across lines. |
| `quantity → discount_percentage` | Not guaranteed: no rule determines the discount solely from quantity. |
| `{order_id, product_id} → quantity` | Invalid: separate lines in one order can contain the same product with different quantities. |
| `{order_id, product_id}` is a candidate key | Invalid: repeated product lines are explicitly permitted (BR-024). |

For example, two lines of the same order can contain the same product with quantities two and three and different discounts. Each line retains a distinct `order_detail_id`. Stock validation must aggregate both quantities, but this requirement does not change the line's grain or key.

The unit price and discount are historical transaction facts. A catalog price update must not change the price previously agreed for an order line. Neither `unit_price` nor `discount_percentage` should be obtained from the current product record when calculating historical sales.

Gross and net line amounts are not stored. If defined strictly as deterministic formulas, adding them as ordinary stored attributes would introduce non-key determinants:

```text
{quantity, unit_price} → gross_amount
{quantity, unit_price, discount_percentage} → discount_amount
{quantity, unit_price, discount_percentage} → net_amount
```

Under fixed formula and rounding semantics, these determinants are not superkeys and the dependent amount attributes would not be prime; the expanded relation would violate 3NF. Calculate the amounts in queries or views instead. HF-35 specifies BRL, exact decimal storage, positive finite prices, inclusive percentage discounts and rounding each net line amount before aggregation under OD-006.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None identified | The candidate key is a single attribute. |
| Transitive dependencies | None confirmed | Transaction prices, discounts and quantities are line-specific facts. |
| 1NF | Pass | Each line represents one product occurrence with individual quantity, price and discount values. |
| 2NF | Pass | No partial dependencies exist. |
| 3NF | Pass | The established non-trivial determinant is order_detail_id, a candidate key; calculated amounts are not stored. |

**Finding / improvement:** None required. Keep positive whole-number quantities (BR-027), the independent line identifier and historical sale conditions. Do not impose a unique constraint on the order-product pair. A 100% discount may produce a zero net amount but does not justify a zero quantity.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

## 7. Associative Entities

These relations have two attributes each, both belonging to the single composite candidate key. Consequently, they have no non-prime attributes. No non-trivial functional dependencies between the individual identifiers have been established; the business rules permit many-to-many participation in each case.

### 7.1. `employee_supervisors`

**Data grain:** One directed employee-supervisor association.  
**Candidate and primary key:** `{employee_id, supervisor_id}`.  
**Business-rule basis:** BR-009-010; OD-001, OD-007, OD-009.

Functional dependencies:

```text
{employee_id, supervisor_id} → employee_id    (trivial)
{employee_id, supervisor_id} → supervisor_id  (trivial)
```

No non-trivial dependencies are established. `employee_id → supervisor_id` does not hold because an employee can have several direct supervisors. `supervisor_id → employee_id` does not hold because one supervisor can supervise several employees. Both columns reference `employees.employee_id` in different relationship roles.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None violating 2NF | Both attributes belong to the composite candidate key. |
| Transitive dependencies | None identified | No non-trivial dependencies between the identifiers are established. |
| 1NF | Pass | One association per row; each identifier is an individual value. |
| 2NF | Pass | No non-prime attributes exist. |
| 3NF | Pass | No non-trivial dependency violating 3NF exists. |

**Finding / improvement:** None required for normalization. Retain the composite key and both foreign keys. The CEO without a supervisor, minimum participation of other active employees, prohibition of self-supervision and indirect cycles, and CEO identification require separate integrity validation. For example, a pair of reciprocal reporting links could satisfy the keys but violate the hierarchy policy.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 7.2. `product_suppliers`

**Data grain:** One product-supplier association.  
**Candidate and primary key:** `{product_id, supplier_id}`.  
**Business-rule basis:** BR-015-016; OD-003, OD-007.

Functional dependencies:

```text
{product_id, supplier_id} → product_id   (trivial)
{product_id, supplier_id} → supplier_id  (trivial)
```

No non-trivial dependencies are established. A product may have several suppliers, and a supplier may provide several products. Neither identifier determines the other. Product and supplier names reside in their respective master relations rather than being copied into this association.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None violating 2NF | Both attributes belong to the composite candidate key. |
| Transitive dependencies | None identified | No non-trivial dependencies between the identifiers are established. |
| 1NF | Pass | Each row contains one product-supplier pair. |
| 2NF | Pass | No non-prime attributes exist. |
| 3NF | Pass | No non-trivial dependency violating 3NF exists. |

**Finding / improvement:** None required. The composite key prevents duplicate associations. Mandatory participation on both sides requires cross-entity validation. If future sourcing attributes such as supplier-specific purchase prices are introduced, review their grain and dependencies before adding them.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

### 7.3. `order_shippers`

**Data grain:** One order-shipper association.  
**Candidate and primary key:** `{order_id, shipper_id}`.  
**Business-rule basis:** BR-040-042, BR-048, BR-058; OD-004, OD-007.

Functional dependencies:

```text
{order_id, shipper_id} → order_id   (trivial)
{order_id, shipper_id} → shipper_id (trivial)
```

No non-trivial dependencies are established. An order can use multiple shipping companies, and one shipping company can serve multiple orders. Neither identifier determines the other.

| Review criterion | Result | Justification |
| --- | --- | --- |
| Partial dependencies | None violating 2NF | Both attributes belong to the composite candidate key. |
| Transitive dependencies | None identified | No non-trivial dependencies between the identifiers are established. |
| 1NF | Pass | Each carrier assignment is a separate record. |
| 2NF | Pass | No non-prime attributes exist. |
| 3NF | Pass | No non-trivial dependency violating 3NF exists. |

**Finding / improvement:** None required. The composite key prevents duplicate assignments; a foreign key alone does not guarantee that each order has at least one shipper. If individual shipments, partial deliveries or per-carrier freight become requirements, revisit the conceptual and logical models; repeated shipment events are not the same fact as carrier associations.

**Final assessment:** Retain the relation; 3NF compliant under the documented dependencies.

## 8. Data anomalies and design rationale

| Anomaly / risk | Example of a problematic structure | Current or approved design response |
| --- | --- | --- |
| Insertion anomaly | Store customer registration only in a combined sales relation. A customer without orders cannot be registered independently. | Separate customers from orders; preserve BR-001. |
| Update anomaly | Copy current product, category, supplier or employee names into unrelated associative or transactional rows. | Keep master and reference attributes in their owning relations. |
| Deletion anomaly | Store product registration only in order lines; deleting the last line may remove the product's registration. | Separate products from order_details and protect historical references. |
| Repeating groups | Store multiple products, suppliers, supervisors or carriers as a list inside a parent record. | Use separate order lines and many-to-many associations. |
| Partial dependency | Copy product_name into product_suppliers, where it depends on only product_id. | Retain only the association identifiers; source the name from products. |
| Transitive dependency | Copy category_name into products, introducing product_id → category_id → category_name. | Store the category name in categories. |
| Employee-status inconsistency | Store a non-null effective termination_date while retaining is_active = true. | Approved finding NR-001: remove the stored Boolean and derive the status. |
| Loss of historical facts | Replace the historical order-line price or delivery address with current master data. | Preserve transaction price, discount and order-specific delivery facts. |

### 8.1. Distinct facts versus redundant representations

| Attribute or fact | Grain / meaning | Treatment |
| --- | --- | --- |
| `products.unit_price` | Current catalog price per product. | Retain. |
| `order_details.unit_price` | Agreed transaction unit price per order line. | Retain; not derived from the current catalog. |
| `customers.address` and related attributes | Customer's current registered address. | Retain. |
| `orders.delivery_address` and related attributes | Destination recorded for one order. | Retain as a separate historical fact. |
| `products.units_in_stock` | Current available balance in the existing inventory model. | Retain; stock accounting policy specified in HF-35. |
| Gross and net line amounts | Values calculated from quantity, transaction price and discount. | Derive when required; do not add independently stored amounts. |
| Total units sold | Aggregation of eligible sales lines. | Derive from qualifying non-cancelled transaction lines; distinguish accepted demand from dispatched sales. |
| Employee active status | Whether an employee has an effective recorded termination under the approved policy. | Derive; remove the stored attribute. |

Normalization does not require eliminating every repeated value or every similar-looking attribute. The relevant question is whether the attributes represent the same fact at the same grain and whether the established functional dependencies satisfy the target normal form.

## 9. Approved structural refinement - NR-001

| Field | Decision |
| --- | --- |
| Finding ID | NR-001 |
| Affected relation | `employees` |
| Baseline attributes | `termination_date`, `is_active` |
| Related business rule | BR-054 (also affects the interpretation of active employee in BR-010) |
| Issue | Potential redundant status and update anomaly under an effective-termination-only policy. |
| Resolution | Remove the stored `is_active` attribute; derive active status from `termination_date`. |
| Decision status | Approved during HF-32. |
| Artifact status | NR-001 incorporated into the completed HF-32 model and later revisions. |

### 9.1. Approved employment-status policy

For the current ERP scope, an employee is considered active if no effective termination has been recorded. An employee who leaves the company is retained, and the effective termination date is recorded. A recorded effective termination date indicates that the employee is inactive. Scheduled future termination dates, temporary suspension, leave and other independent operational inactivity states are not represented by this policy. If those requirements are introduced, the employment lifecycle must be reviewed rather than overloading `termination_date`.

| Recorded `termination_date` | Derived `is_active` |
| --- | --- |
| Absent / NULL | TRUE |
| Effective termination date | FALSE |

The termination date must represent an actual termination event and must not precede the hiring date. Rehire and historical employment periods are outside the current scope, as confirmed in HF-35. The one-row-per-employee model does not represent separate employment periods.

### 9.2. Design alternatives considered

| Alternative | Assessment |
| --- | --- |
| Keep the date and an independent stored flag | Potentially appropriate if operational inactivity can occur without termination. Not required by the approved scope; independent storage creates an avoidable consistency risk under the selected policy. |
| Move the status and extension into a separate employee_details relation | Not justified by the established dependencies. A vertical split would add a relationship without resolving redundant status semantics. |
| Remove the stored flag and derive the status | Selected. Preserves the employee grain and historical retention while removing the redundant representation. |

### 9.3. Illustrative future query expression

The following is an illustration of the approved semantics for a query or view, not an implemented schema change:

```sql
CASE
    WHEN termination_date IS NULL THEN TRUE
    ELSE FALSE
END AS is_active
```

The derived alias may appear in views and query results; it is not an attribute stored independently in the base relation. Physical modeling will specify data types and validation of effective termination dates. The existing hierarchy and employee references remain intact.

### 9.4. Structural impact at HF-32

| Metric | Reviewed baseline | Approved target |
| --- | ---: | ---: |
| Relations | 12 | 12 |
| Attributes in employees | 15 | 14 |
| Attributes in the model | 69 | 68 |
| Primary keys | 12 | 12 |
| Alternate keys | 2 | 2 |
| Foreign-key relationships | 16 | 16 |
| Composite primary keys | 3 | 3 |
| Identifying relationships | 6 | 6 |
| Non-identifying relationships | 10 | 10 |

No conceptual entity, primary or foreign key, cardinality or relationship type changes. The conceptual model therefore needs no structural modification for NR-001.

## 10. Integrity requirements and physical-design handoff

A relation can satisfy 3NF while violating business rules. Normalization alone does not enforce referential integrity, numeric ranges, dates, hierarchy acyclicity, minimum participation or stock consistency. HF-35 resolves the business policies below; implementation remains a separate task.

| Topic | Approved policy and required implementation follow-up | Traceability |
| --- | --- | --- |
| Minimum participation | Validate final committed state of atomic operations for required associations. | BR-014-016, BR-023, BR-035, BR-041, BR-070; OD-003 |
| Employee hierarchy | Explicit CEO role, exactly one when workforce is active; active-only reporting links, no cycles and atomic succession. | BR-009-010, BR-062, BR-068; OD-001, OD-007, OD-009 |
| Employment lifecycle | Age at hire at least 16, effective date ordering and retention of former employees; rehire outside scope. | BR-011-012, BR-054, BR-067; NR-001 |
| Inventory | Deduct on acceptance, adjust pending allocations, restore on cancellation/eligible deletion and prevent concurrent over-allocation. | BR-019, BR-021, BR-034-036; OD-005 |
| Prices and quantities | Positive integer quantities, positive finite BRL prices, inclusive percentage discounts and line-level rounding. | BR-018, BR-026-033, BR-063-064; OD-006 |
| Shipping | Full-order dispatch, multiple carriers, non-negative freight, optional delivery postal code. | BR-041-048, BR-066; OD-004 |
| Historical retention | Preserve terminal orders, former employees, referenced customers and products; allow only eligible pending-order deletion. | BR-052-058, BR-069; OD-007 |
| Reference domains | ISO alpha-3 codes, trimmed case-insensitive name uniqueness, nonblank mandatory text and optional text as NULL. | BR-060-061, BR-065; OD-008 |

These requirements are not additional normalization violations. See [Physical Design](physical-design.md) and [Implementation Decisions](implementation-decisions.md) for enforcement specifications and open technical work.

## 11. Documentation reconciliation and acceptance

### 11.1. HF-32 repository updates (historical)

| Artifact | Required change |
| --- | --- |
| `docs/diagrams/logical-data-model.drawio` | Remove `employees.is_active`; retain `termination_date` and all existing keys and relationships. |
| `docs/diagrams/logical-data-model.drawio.png` | Export the revised logical model. |
| `docs/diagrams/conceptual-data-model.drawio` and `.png` | No structural change required. |
| `docs/business-rules.md` | Refine BR-054, preserve its ID and Q34 history, and update employee-status notes, lifecycle decision register and acceptance scenario. |
| `docs/data-dictionary.md` | Remove the stored is_active entry, document derived status and effective termination semantics, update attribute counts (14 for employees; 68 total), and reconcile references to NR-001 and OD-007. |
| `README.md` | Link this review, update model totals if listed, and update the roadmap after the task is completed. |
| `docs/normalization-review.md` | Record the review, approved finding and final reconciliation status before merge. |

Suggested revised wording for BR-054:

> An employee who leaves the company must be retained rather than deleted, and the effective employment termination date must be recorded. An employee is active if and only if no effective termination date has been recorded. Employment status is derived and is not stored as an independent attribute. Scheduled future termination dates and temporary inactivity states are outside the current scope.

Preserve the original Q34 answer and identify this wording as a refinement approved in HF-32, not a replacement of the original questionnaire history. No change to the number or identity of business rules is required for NR-001.

### 11.2. Design-level acceptance scenarios

These are review and future validation scenarios; they have not been executed against a database.

| Scenario | Expected result |
| --- | --- |
| Register an employee with no effective termination date. | Derived active status is TRUE. |
| Record an effective termination date for an employee. | Employee is retained; derived active status is FALSE. |
| Attempt to record a scheduled future termination as an effective termination. | Reject under the approved employment policy. |
| Attempt to supply a contradictory stored active status. | Not applicable: no independent stored status attribute exists in the target relation. |
| Reference a retained former employee from an existing historical order. | Historical reference remains valid. |
| Change the current product price after a sale. | Existing order-line price remains unchanged. |
| Change a customer's registered address after an order. | Existing order delivery facts remain unchanged. |
| Store two lines for the same product in one order. | Allowed subject to stock and other business rules; distinct line identifiers are retained. |
| Repeat an identical product-supplier, employee-supervisor or order-shipper pair. | Reject under the composite key. |

### 11.3. HF-32 acceptance checklist (historical)

- [x] All 12 relations reviewed using their documented data grain.
- [x] Candidate keys and relevant functional dependencies identified.
- [x] First Normal Form evaluated for all relations.
- [x] Second Normal Form evaluated for all relations.
- [x] Third Normal Form evaluated for all relations.
- [x] Partial and transitive dependencies investigated.
- [x] Potential data anomalies and historical data preservation documented.
- [x] NR-001 approved and its impact documented.
- [x] Normalization review document prepared.
- [x] Revised logical Draw.io model and PNG reconciled with NR-001.
- [x] Business rules and data dictionary reconciled with the approved target.
- [x] Final attribute counts, keys and relationship consistency verified against updated artifacts.
- [x] README and review status updated.
- HF-32 is complete according to the project workflow; historical PR details remain in GitHub and Jira.

## 12. HF-35 follow-up normalization assessment

The HF-35 implementation decision review introduced two new attributes and refined one domain. These changes are assessed against the original normalization findings rather than replacing the HF-32 history.

### 12.1. Employee CEO role

The new attribute `employees.is_ceo` represents the current CEO role, not active employment. The employee identifier remains the only candidate key.

Current relevant dependency:

```text
employee_id → {first_name, last_name, job_title, is_ceo,
               birth_date, hire_date, termination_date, address,
               city, region, country_code, postal_code,
               phone, phone_extension}
```

Neither the free-text job title nor the absence of a termination date determines the CEO flag. Other active employees have is_ceo = FALSE; a former employee must also have is_ceo = FALSE. At most one TRUE value is permitted, but FALSE is shared among employees, so the flag is not a candidate key. Conditional role and hierarchy rules are integrity constraints, not an unconditional non-key functional dependency over the employee relation.

The new flag is an independent organizational fact, unlike the redundant is_active value removed through NR-001. All three normal forms continue to hold under the documented dependencies. The current relation contains 15 attributes.

### 12.2. Order cancellation

The new attribute `orders.cancel_date` records the effective cancellation date of an individual order. The current dependency is:

```text
order_id → {customer_id, employee_id, order_date, ship_date,
            cancel_date, freight_cost, delivery_recipient,
            delivery_address, delivery_country_code,
            delivery_city, delivery_region, delivery_postal_code}
```

The mutual-exclusion rule for ship_date and cancel_date restricts valid states; neither event date universally determines the other. In particular, many orders may lack a dispatch date while having different cancellation dates or no cancellation date. The order identifier remains the candidate key.

Order status is derived from the presence of the two dates, not stored independently, avoiding contradictory representations. The new relation contains 13 attributes and continues to satisfy 1NF, 2NF and 3NF. Making delivery_postal_code nullable does not introduce a repeating group, partial dependency or transitive dependency. No trusted functional dependency from postal code to other location fields is assumed.

### 12.3. Alternate keys

HF-35 defines country and category name uniqueness using trimmed, case-normalized values. The logical candidate keys remain the respective code or identifier and the business name interpreted according to this comparison policy. Unique expression indexes implement this policy. No new determinant or decomposition is required.

### 12.4. Reconciled counts

| Metric | HF-32 reviewed baseline | HF-32 approved target | HF-35 current target |
| --- | ---: | ---: | ---: |
| Relations | 12 | 12 | 12 |
| Attributes in employees | 15 | 14 | 15 |
| Attributes in orders | 12 | 12 | 13 |
| Total attributes | 69 | 68 | 70 |
| Primary keys | 12 | 12 | 12 |
| Alternate keys | 2 | 2 | 2 |
| Foreign-key relationships | 16 | 16 | 16 |
| Composite primary keys | 3 | 3 | 3 |
| Identifying relationships | 6 | 6 | 6 |
| Non-identifying relationships | 10 | 10 | 10 |

The current model contains 49 mandatory and 21 nullable attributes. No additional decomposition or relationship change is needed for the HF-35 refinements.

## 13. Conclusion

HF-32 identified a conditional employment-status redundancy and resolved it with NR-001. The HF-35 refinements add independent facts and preserve that resolution. All 12 current relations satisfy 1NF, 2NF and 3NF under the documented functional dependencies and business scope. No claim is made about dependencies not established by the requirements.

The current target comprises 12 relations, 70 attributes, 12 primary keys, two alternate keys and 16 foreign-key relationships. Reconcile the final documentation and diagram exports in the HF-35 pull request. PostgreSQL implementation and executed validation remain subsequent tasks.
