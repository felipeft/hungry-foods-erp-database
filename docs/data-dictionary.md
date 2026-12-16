# Data Dictionary

**Project:** Hungry Foods – ERP Database  
**Epic:** Database Modeling  
**Task:** Design logical data model  
**Status:** HF-32 normalized logical-model target — pending final artifact reconciliation and physical design

## 1. Purpose and scope

This dictionary defines the meaning, grain, logical domains, keys, required attributes, uniqueness and business-rule traceability of the 12 relational entities in the Hungry Foods transactional database. It accompanies the [Logical Data Model](diagrams/logical-data-model.drawio), [Conceptual Data Model](diagrams/conceptual-data-model.drawio), [Business Rules](business-rules.md), [Project Requirements](requirements.md) and [Project Conventions](conventions.md).

The attribute inventory and key roles describe the approved normalized logical target, including NR-001 (see [Normalization Review](normalization-review.md)). The updated Draw.io model must be reconciled against this inventory before merge. Required/optional attributes follow the modeling exercises and the revised business rules; exercise-level assumptions are explicitly distinguished from approved business requirements. This is not a physical schema or evidence that any constraint has been implemented or tested.

## 2. Reading conventions

| Term | Meaning |
| --- | --- |
| PK | Primary key; the listed key identifies a row and is mandatory. |
| FK | Foreign key; references a key of a related entity. |
| AK | Alternate candidate key; mandatory and unique, but not the selected primary key. |
| PK, FK | Attribute participates in a primary key and also references another entity. |
| Required = Yes | Attribute must have a value in the logical baseline. This does not establish a default or the timing of input validation. |
| Required = No | Attribute may be absent when unknown or not applicable, subject to later lifecycle rules. |
| Individually unique = Yes | No two records may share the same value of this attribute within the table. |
| Individually unique = No | No individual uniqueness constraint is specified; composite uniqueness may still apply. |
| Logical domain | Semantic category of valid values, not a PostgreSQL data type. |
| BR / OD | Rule or decision-register identifier in business-rules.md. |
| Logical exercise / design | An attribute-level assumption or structural choice made during modeling, rather than a separately numbered business rule. |

All identifiers use English snake_case. Identifier domains used in referencing columns must be compatible with their referenced keys. Telephone numbers, extensions and postal codes are textual identifiers, not numeric measurements. Null, zero and empty text are distinct; exact text validation and default policies are deferred.

## 3. Entity inventory

| Entity | Classification | Grain | Attributes |
| --- | --- | --- | ---: |
| `countries` | Reference Data | One country or territory in the reference catalog. | 2 |
| `categories` | Reference Data | One product category. | 3 |
| `customers` | Master Data | One registered customer. | 10 |
| `employees` | Master Data | One registered employee. | 14 |
| `shippers` | Master Data | One shipping company. | 4 |
| `suppliers` | Master Data | One supplier. | 4 |
| `products` | Master Data | One registered product. | 7 |
| `orders` | Transactional Data | One customer order. | 12 |
| `order_details` | Transactional Data | One individual line of an order, including repeated products on distinct lines. | 6 |
| `employee_supervisors` | Associative Entity | One directed employee-supervisor association. | 2 |
| `product_suppliers` | Associative Entity | One association between a product and a supplier. | 2 |
| `order_shippers` | Transactional Data / Associative Entity | One association between an order and a shipping company. | 2 |

**Model totals:** 12 tables, 68 attributes (counted per table), 12 primary keys, 2 alternate keys, and 16 foreign-key relationships. Three primary keys are composite; eight are surrogate and one is natural.

## 4. Attribute definitions

### 4.1. `countries`

**Classification:** Reference Data  
**Purpose:** Provide a common geographic reference for registrations and delivery destinations.  
**Data grain:** One country or territory in the reference catalog.  
**Primary key:** `country_code`  
**Candidate keys:** `country_code`; `country_name`  
**Alternate keys:** `country_name`

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `country_code` | Stable code identifying a country or territory in the catalog. | Country code | PK | Yes | Yes | BR-060; OD-008 |
| `country_name` | Canonical display name of the country or territory. | Name text | AK | Yes | Yes | BR-060; OD-008 |

**Design notes:** The natural key is used by all geographic foreign keys. The exact code standard (e.g., ISO 3166-1 alpha-2), code changes and name comparison policy remain open under OD-008. Do not infer citizenship, tax jurisdiction or shipping rates from this reference alone.

### 4.2. `categories`

**Classification:** Reference Data  
**Purpose:** Classify products into business-defined categories.  
**Data grain:** One product category.  
**Primary key:** `category_id`  
**Candidate keys:** `category_id`; `category_name`  
**Alternate keys:** `category_name`

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `category_id` | Independent identifier of the category. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `category_name` | Canonical name of the category. | Name text | AK | Yes | Yes | BR-061; OD-008 |
| `description` | Optional explanation of the category and its scope. | Descriptive text | — | No | No | Logical exercise |

**Design notes:** A category has at least one product in a valid business state (BR-014), and each product belongs to exactly one category (BR-013). A populated category cannot be deleted (BR-055). Creation and reclassification workflows are open under OD-003; a foreign key alone does not guarantee the minimum child count.

### 4.3. `customers`

**Classification:** Master Data  
**Purpose:** Store customer registration, contact and address information.  
**Data grain:** One registered customer.  
**Primary key:** `customer_id`  
**Candidate keys:** `customer_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `customer_id` | Independent identifier of the customer. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `customer_name` | Registered customer or business name. | Name text | — | Yes | No | BR-003; logical exercise |
| `contact_name` | Name of the customer contact person. | Name text | — | No | No | Logical exercise |
| `contact_title` | Role or job title of the customer contact. | Role text | — | No | No | Logical exercise |
| `phone` | Customer contact telephone number. | Telephone text | — | Yes | No | BR-005 |
| `address` | Registered street address of the customer. | Address text | — | No | No | Logical exercise |
| `city` | City of the registered address. | Place name | — | No | No | Logical exercise |
| `region` | State, province or comparable administrative region. | Place name | — | No | No | Logical exercise |
| `country_code` | Country associated with the customer registration. | Country code | FK → `countries.country_code` | Yes | No | BR-004 |
| `postal_code` | Postal or ZIP code of the registered address. | Postal code text | — | No | No | Logical exercise |

**Design notes:** Names may repeat and telephone numbers may be shared. The contact-person structure follows the commercial customer interpretation adopted during logical modeling; formal individual/business classification is outside the current model. A customer may have no orders (BR-001). Historical orders retain their own delivery destination (BR-006, BR-039). Customers with historical orders must not be deleted (BR-053).

### 4.4. `employees`

**Classification:** Master Data  
**Purpose:** Store employee identity, employment, contact and geographic information.  
**Data grain:** One registered employee.  
**Primary key:** `employee_id`  
**Candidate keys:** `employee_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `employee_id` | Independent identifier of the employee. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `first_name` | Given name of the employee. | Name text | — | Yes | No | Logical exercise |
| `last_name` | Family name of the employee. | Name text | — | Yes | No | Logical exercise |
| `job_title` | Current job title of the employee. | Role text | — | Yes | No | Logical exercise; OD-009 |
| `birth_date` | Employee date of birth. | Calendar date | — | Yes | No | BR-011–012 |
| `hire_date` | Date on which the employee was hired. | Calendar date | — | Yes | No | BR-011–012 |
| `termination_date` | Effective employment termination date; absent for an active employee. Scheduled future terminations are outside scope. | Effective calendar date | — | No | No | BR-054; NR-001 |
| `address` | Employee registered street address. | Address text | — | No | No | Logical exercise |
| `city` | City of the registered address. | Place name | — | No | No | Logical exercise |
| `region` | State, province or comparable administrative region. | Place name | — | No | No | Logical exercise |
| `country_code` | Country associated with the employee registration. | Country code | FK → `countries.country_code` | Yes | No | BR-049 |
| `postal_code` | Postal or ZIP code of the registered address. | Postal code text | — | No | No | Logical exercise |
| `phone` | Employee contact telephone number. | Telephone text | — | No | No | Logical exercise |
| `phone_extension` | Telephone extension, if applicable. | Telephone extension text | — | No | No | Logical exercise |

**Design notes:** Hiring must not precede birth; age at hiring must be at least 16 under the fictional business rule. Former employees are retained and their effective termination date is recorded (BR-054; NR-001). Active status is derived as `termination_date IS NULL`; no independent status Boolean is stored. Effective termination must not precede hiring or be scheduled in the future. Temporary inactivity states are outside scope; rehire and former-employee assignment policies remain open (OD-007). No direct supervisor FK is stored here. Supervisor associations reside in employee_supervisors. CEO identification cannot be assumed to be guaranteed by free-text job_title (OD-009).

### 4.5. `shippers`

**Classification:** Master Data  
**Purpose:** Store shipping company registration and contact information.  
**Data grain:** One shipping company.  
**Primary key:** `shipper_id`  
**Candidate keys:** `shipper_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `shipper_id` | Independent identifier of the shipping company. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `shipper_name` | Registered or trading name of the shipping company. | Name text | — | Yes | No | Logical exercise |
| `country_code` | Country associated with the shipping company registration. | Country code | FK → `countries.country_code` | Yes | No | BR-050 |
| `phone` | Shipping company contact telephone number. | Telephone text | — | No | No | Logical exercise |

**Design notes:** A shipping company may exist without assignments and may serve many orders (BR-040). Its assignments are stored in order_shippers, not directly on orders. No unique constraint on name or telephone is assumed.

### 4.6. `suppliers`

**Classification:** Master Data  
**Purpose:** Store supplier registration and contact information.  
**Data grain:** One supplier.  
**Primary key:** `supplier_id`  
**Candidate keys:** `supplier_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `supplier_id` | Independent identifier of the supplier. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `supplier_name` | Registered or trading name of the supplier. | Name text | — | Yes | No | Logical exercise |
| `country_code` | Country associated with the supplier registration. | Country code | FK → `countries.country_code` | Yes | No | BR-059 |
| `phone` | Supplier contact telephone number. | Telephone text | — | No | No | Logical exercise |

**Design notes:** The country relationship was introduced during logical modeling and added to the conceptual model. A supplier must be associated with at least one product (BR-016). Supplier-product links are stored in product_suppliers. Supplier contracts, purchase transactions and historical lot tracing are not modeled. Supplier removal and minimum participation workflows remain open (OD-003, OD-007).

### 4.7. `products`

**Classification:** Master Data  
**Purpose:** Store product catalog, packaging, current selling price and inventory information.  
**Data grain:** One registered product.  
**Primary key:** `product_id`  
**Candidate keys:** `product_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `product_id` | Independent identifier of the product. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `product_name` | Commercial name of the product. | Name text | — | Yes | No | BR-017 |
| `category_id` | Category to which the product belongs. | Category identifier | FK → `categories.category_id` | Yes | No | BR-013 |
| `unit_price` | Current catalog selling price per commercial unit. | Monetary amount | — | Yes | No | BR-018; OD-006 |
| `units_in_stock` | Current available quantity in commercial units, subject to the stock accounting policy. | Non-negative whole-unit count (baseline) | — | Yes | No | BR-019, BR-034; OD-005 |
| `quantity_per_unit` | Optional descriptive packaging or unit-of-sale information. | Packaging description text (baseline) | — | No | No | Logical exercise; OD-008 |
| `is_discontinued` | Indicates whether the product is outside the regular product line. | Boolean status | — | Yes | No | BR-020–021 |

**Design notes:** Catalog unit price must be greater than zero and stock must not be negative. A discontinued product may still be sold subject to stock rules. Each product has at least one supplier (BR-015); links are stored in product_suppliers. A product referenced by historical orders must not be deleted (BR-052). The stock count assumes the whole-unit scope; reservation and deduction timing are not yet defined. Historical sales must use order_details.unit_price, not this catalog value. Total units sold are not stored; valid sales totals can be derived from transaction records once cancellation and reporting policies are defined.

### 4.8. `orders`

**Classification:** Transactional Data  
**Purpose:** Store order-level sales, responsibility, freight and delivery destination information.  
**Data grain:** One customer order.  
**Primary key:** `order_id`  
**Candidate keys:** `order_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `order_id` | Independent identifier of the order. | Surrogate identifier | PK | Yes | Yes | Logical design |
| `customer_id` | Customer who placed the order. | Customer identifier | FK → `customers.customer_id` | Yes | No | BR-001–002 |
| `employee_id` | Employee responsible for the order. | Employee identifier | FK → `employees.employee_id` | Yes | No | BR-007–008 |
| `order_date` | Calendar date on which the order was placed. | Calendar date | — | Yes | No | BR-046; logical exercise |
| `ship_date` | Order-level dispatch date; absent while not dispatched. | Calendar date | — | No | No | BR-045–046, BR-048; OD-004 |
| `freight_cost` | Total freight amount for the order, not a carrier-specific charge. | Non-negative monetary amount | — | Yes | No | BR-043–044, BR-048; logical exercise |
| `delivery_recipient` | Name of the person or organization receiving the order. | Name text | — | Yes | No | BR-037; logical exercise |
| `delivery_address` | Street address recorded for this order's delivery. | Address text | — | Yes | No | BR-006, BR-037, BR-039 |
| `delivery_country_code` | Country of the delivery destination. | Country code | FK → `countries.country_code` | Yes | No | BR-038, BR-047 |
| `delivery_city` | City recorded for delivery. | Place name | — | Yes | No | BR-037; logical exercise |
| `delivery_region` | State, province or comparable delivery region, when applicable. | Place name | — | No | No | Logical exercise |
| `delivery_postal_code` | Postal or ZIP code recorded for delivery. | Postal code text | — | Yes | No | Logical exercise; OD-008 |

**Design notes:** An order must have at least one order line and at least one assigned shipper (BR-023, BR-041). Product and carrier FKs are not stored directly here. Freight may be zero but never negative. Dispatch cannot precede order placement; ship_date is absent before dispatch. Delivery values are a snapshot, independent of later customer-address changes. The model assumes one order-level dispatch date and total freight, not separate shipments; dispatch semantics remain open (OD-004). Required freight, recipient, address, city and postal code are exercise-level baseline assumptions; consider destinations without postal codes during physical design. Dispatched orders cannot be deleted; eligibility for deletion of other orders remains open (BR-056–058, OD-007).

### 4.9. `order_details`

**Classification:** Transactional Data  
**Purpose:** Store individual product lines, quantities and historical sale conditions within orders.  
**Data grain:** One individual line of an order, including repeated products on distinct lines.  
**Primary key:** `order_detail_id`  
**Candidate keys:** `order_detail_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `order_detail_id` | Independent identifier of an individual order line. | Surrogate identifier | PK | Yes | Yes | BR-024; logical design |
| `order_id` | Order to which the line belongs. | Order identifier | FK → `orders.order_id` | Yes | No | BR-023, BR-025 |
| `product_id` | Product sold on this individual line. | Product identifier | FK → `products.product_id` | Yes | No | BR-024–026 |
| `unit_price` | Unit selling price agreed for this line at the time of sale. | Monetary amount | — | Yes | No | BR-030, BR-032–033, BR-051; OD-006 |
| `discount_percentage` | Percentage discount applied to this order line. | Percentage | — | Yes | No | BR-028–029, BR-031–033; OD-006 |
| `quantity` | Number of whole commercial units ordered on the line. | Positive whole-unit count | — | Yes | No | BR-026–027, BR-034 |

**Design notes:** Neither order_id nor product_id is unique, and their combination must not be unique because repeated product lines are allowed. Quantity must be a positive integer; zero, negative and fractional quantities are prohibited (BR-027). A 100% discount is allowed for a positive quantity and still counts toward stock. The proposed discount bounds are 0–100% inclusive; exact representation and transaction-price lower bound are open (OD-006). Historical unit price and discount are stored independently of the catalog. Gross and net line amounts are derived rather than stored. Quantities must be aggregated across repeated lines for stock validation (BR-034). If an order is eligible for deletion, all its lines must be removed (BR-057).

### 4.10. `employee_supervisors`

**Classification:** Associative Entity  
**Purpose:** Represent direct reporting relationships between employees and their supervisors.  
**Data grain:** One directed employee-supervisor association.  
**Primary key:** `employee_id`, `supervisor_id`  
**Candidate keys:** `employee_id`, `supervisor_id` (composite)  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `employee_id` | Employee who reports to the supervisor. | Employee identifier | PK, FK → `employees.employee_id` | Yes | No | BR-009–010 |
| `supervisor_id` | Employee who directly supervises the reporting employee. | Employee identifier | PK, FK → `employees.employee_id` | Yes | No | BR-009–010 |

**Design notes:** The pair is unique as a composite primary key; neither column is individually unique. Both FKs reference employees in different roles. The CEO has no row in the reporting-employee role; no employee may supervise themselves. Other active employees need at least one direct supervisor; multiple supervisors are allowed, and direct or indirect cycles are prohibited. The relationship graph is a DAG under BR-010. CEO identity, inactive supervisors and history policy remain open (OD-007, OD-009). No names, titles or effective dates are stored here.

### 4.11. `product_suppliers`

**Classification:** Associative Entity  
**Purpose:** Represent product sourcing associations.  
**Data grain:** One association between a product and a supplier.  
**Primary key:** `product_id`, `supplier_id`  
**Candidate keys:** `product_id`, `supplier_id` (composite)  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `product_id` | Product available from the associated supplier. | Product identifier | PK, FK → `products.product_id` | Yes | No | BR-015 |
| `supplier_id` | Supplier associated with the product. | Supplier identifier | PK, FK → `suppliers.supplier_id` | Yes | No | BR-015–016 |

**Design notes:** The pair is unique as a composite primary key; neither column is individually unique. A product must have at least one supplier and a supplier at least one product. The association does not identify purchase orders, stock lots, contract periods or procurement prices. Minimum participation must be validated beyond the foreign keys (OD-003).

### 4.12. `order_shippers`

**Classification:** Transactional Data / Associative Entity  
**Purpose:** Represent the shipping companies assigned to a customer order.  
**Data grain:** One association between an order and a shipping company.  
**Primary key:** `order_id`, `shipper_id`  
**Candidate keys:** `order_id`, `shipper_id` (composite)  
**Alternate keys:** None

| Attribute | Description | Logical domain | Key / reference | Required | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | :---: | --- |
| `order_id` | Order assigned to the associated shipping company. | Order identifier | PK, FK → `orders.order_id` | Yes | No | BR-041–042 |
| `shipper_id` | Shipping company assigned to the order. | Shipper identifier | PK, FK → `shippers.shipper_id` | Yes | No | BR-040–042 |

**Design notes:** The pair is unique as a composite primary key; neither column is individually unique. Every order needs at least one association; a shipper may have none. This represents carrier assignment, not an individual shipment, parcel or dispatch event (BR-048). Removal with an eligible deleted order is proposed by BR-058; the final lifecycle behavior remains open.

## 5. Relationship and participation inventory

The following table expresses the multiplicity at each end of the logical relationship. Each child row refers to exactly one parent. Parent participation may be optional or mandatory depending on the business rule. Identifying relationships contribute the foreign key to the child primary key.

| Parent key | Child foreign key | Parent per child | Children per parent | Relationship type | Rule / basis |
| --- | --- | :---: | :---: | --- | --- |
| `countries.country_code` | `customers.country_code` | 1..1 | 0..N | Non-identifying | BR-004 |
| `countries.country_code` | `employees.country_code` | 1..1 | 0..N | Non-identifying | BR-049 |
| `countries.country_code` | `shippers.country_code` | 1..1 | 0..N | Non-identifying | BR-050 |
| `countries.country_code` | `suppliers.country_code` | 1..1 | 0..N | Non-identifying | BR-059 |
| `countries.country_code` | `orders.delivery_country_code` | 1..1 | 0..N | Non-identifying | BR-038 |
| `customers.customer_id` | `orders.customer_id` | 1..1 | 0..N | Non-identifying | BR-001–002 |
| `employees.employee_id` | `orders.employee_id` | 1..1 | 0..N | Non-identifying | BR-007–008 |
| `categories.category_id` | `products.category_id` | 1..1 | 1..N | Non-identifying | BR-013–014 |
| `orders.order_id` | `order_details.order_id` | 1..1 | 1..N | Non-identifying | BR-023, BR-025 |
| `products.product_id` | `order_details.product_id` | 1..1 | 0..N | Non-identifying | BR-022, BR-025 |
| `employees.employee_id` | `employee_supervisors.employee_id` | 1..1 | 0..N (conditional) | Identifying | BR-009–010 |
| `employees.employee_id` | `employee_supervisors.supervisor_id` | 1..1 | 0..N | Identifying | BR-009–010 |
| `products.product_id` | `product_suppliers.product_id` | 1..1 | 1..N | Identifying | BR-015 |
| `suppliers.supplier_id` | `product_suppliers.supplier_id` | 1..1 | 1..N | Identifying | BR-015–016 |
| `orders.order_id` | `order_shippers.order_id` | 1..1 | 1..N | Identifying | BR-041–042 |
| `shippers.shipper_id` | `order_shippers.shipper_id` | 1..1 | 0..N | Identifying | BR-040 |

The general 0..N reporting multiplicity is restricted by BR-010: zero direct supervisors for the CEO and one or more for other active employees. Foreign keys validate child-to-parent references but do not guarantee a minimum child count, an acyclic hierarchy or a valid committed business operation.

## 6. Cross-entity validation and lifecycle requirements

| Topic | Expected logical behavior | Rule / decision |
| --- | --- | --- |
| Minimum participation | A valid order has at least one line and carrier; products have suppliers, and categories and suppliers cannot remain unassociated. The atomic operation design is still open. | BR-014–016, BR-023, BR-035, BR-041; OD-003 |
| Organizational hierarchy | No self-supervision or cycles; CEO has no supervisor; other active employees require at least one direct supervisor. Multiple supervisors are allowed. | BR-009–010; OD-001, OD-007, OD-009 |
| Employment dates and status | Age at hiring is at least 16; hiring does not precede birth; former employees remain registered with an effective termination date; active status is derived. Effective-date validation and rehire policy remain for physical design. | BR-011–012, BR-054 |
| Catalog and inventory | Positive catalog price, non-negative available stock; discontinued products may still be sold with sufficient stock. | BR-018–021 |
| Order quantities | Each line contains positive whole units; aggregate repeated product lines before comparing with available stock. Concurrent allocation must not overdraw stock. | BR-024–027, BR-034–036; OD-005 |
| Sales pricing | Store transaction price and percentage discount independently of current catalog price; a 100% discount is allowed. Exact price bounds and percentage encoding are open. | BR-028–033, BR-051; OD-006 |
| Delivery | Preserve order-specific destination; international delivery is allowed; freight is non-negative; dispatch cannot precede order placement. | BR-006, BR-037–039, BR-043–048; OD-004 |
| Historical retention | Do not delete customers or products protected by historical-order rules, populated categories or dispatched orders; retain former employees. | BR-052–056 |
| Eligible order deletion | Remove related order lines; carrier removal and stock release remain proposed pending lifecycle and allocation policy. | BR-057–058; OD-005, OD-007 |

These are expected behaviors, not SQL constraint specifications. Cross-row and concurrent-operation rules require additional design and testing. No cascading action, trigger, locking mechanism or transaction isolation level is selected here.

## 7. Derived values and intentionally separated facts

| Value / fact | Source or storage approach | Rationale |
| --- | --- | --- |
| Current product price | `products.unit_price` | Current catalog value, not a historical sale price. |
| Transaction unit price | `order_details.unit_price` | Preserves the agreed price of a specific sale line. |
| Gross line amount | Quantity multiplied by transaction unit price | Derived; no stored subtotal in the current model. |
| Net line amount | Gross amount reduced by the percentage discount | Derived; if expressed as 0–100%, divide the percentage by 100. Rounding policy remains open. |
| Order merchandise total | Sum of net line amounts | Derived; order-level freight is separate. Final total and tax treatment are not defined. |
| Units sold | Aggregate quantities of qualifying transaction lines | Derived after order lifecycle/reporting policy is defined. Not stored in products. |
| Registered versus delivery address | `customers` registration attributes versus `orders.delivery_*` | Different facts at different grains; preserve historical destinations. |
| Employment status | `employees.termination_date IS NULL` | Derived under BR-054 and NR-001; no independently stored Boolean. |

## 8. Open decisions and physical-design handoff

The supervision and quantity policies are resolved (OD-001 and OD-002). The following topics are intentionally not finalized by this dictionary. Refer to the current decision register in [Business Rules](business-rules.md).

| ID | Topic | Remaining work |
| --- | --- | --- |
| OD-003 | Minimum participation | Define atomic creation, removal and reclassification workflows for mandatory associations. |
| OD-004 | Multi-carrier semantics | Confirm meaning of order-level dispatch date and freight; evaluate whether partial dispatches require a new entity. |
| OD-005 | Inventory accounting | Define reservation, deduction, release, cancellation and concurrent allocation semantics. |
| OD-006 | Pricing | Confirm transaction price bounds, discount bounds/encoding, currency, precision, rounding and correction policy. |
| OD-007 | Lifecycle | Define deletion eligibility, cancellation, inactive employee assignments, supplier and hierarchy retention, effective termination date validation, and rehire semantics. |
| OD-008 | Reference and attribute domains | Confirm country code format, name comparison, packaging description, text validity and exercise-level nullability assumptions (including international postal codes). |
| OD-009 | CEO identity | Define unambiguous CEO identification, top-level role uniqueness, succession and initial population. |

Physical design will select PostgreSQL data types, lengths, numerical precision and scale, identity strategies, defaults, named constraints, referential actions and indexes. The requirement that quantities are whole numbers must be enforced without silently accepting fractional input through coercion. The approved normalization refinement removes the stored employee status attribute; corresponding dictionary and diagram changes must be versioned together.

## 9. Review and acceptance

| Check | Result |
| --- | --- |
| Entity inventory | 12 tables documented. |
| Attribute inventory | 68 attributes in the approved target; final diagram reconciliation pending. |
| Primary and alternate keys | 12 primary keys and 2 alternate keys documented. |
| Foreign keys | 16 relationships documented, including both employee roles. |
| Composite uniqueness | All three associative primary-key combinations documented; component attributes are not individually unique. |
| Logical domains and required attributes | Documented as the preliminary baseline. |
| Business-rule traceability | Rule identifiers and outstanding decisions linked to the relevant attributes and relationships. |
| PostgreSQL implementation and tests | Not performed; outside this task. |
| Normalization | Reviewed in HF-32; approved target satisfies 1NF–3NF under documented assumptions. See NR-001. |

This dictionary is ready for repository review alongside the conceptual and logical diagrams and the revised business rules. It must be updated when subsequent modeling decisions are approved.
