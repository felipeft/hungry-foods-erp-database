# Data Dictionary

**Project:** Hungry Foods - ERP Database  
**Project stage:** Database Implementation  
**Task:** HF-35 refinement of the HF-34 data dictionary  
**Status:** Design specification; implementation pending

## 1. Purpose and scope

This dictionary describes the 12 tables in the Hungry Foods database, including their logical domains, PostgreSQL column types, keys, nullability, defaults and business-rule references.

The normalized model from HF-32 is preserved, including NR-001. HF-35 adds is_ceo and cancel_date and makes the delivery postal code optional. The column specifications follow the [physical model](diagrams/physical-data-model.drawio) and [physical design](physical-design.md). See also the [logical model](diagrams/logical-data-model.drawio), [conceptual model](diagrams/conceptual-data-model.drawio), [business rules](business-rules.md), [requirements](requirements.md) and [normalization review](normalization-review.md) and [implementation decisions](implementation-decisions.md).

These are design specifications. The PostgreSQL schema and constraints have not been implemented or tested.

## 2. Reading conventions

| Term | Meaning |
| --- | --- |
| PK | Primary key; the listed key identifies a row and is mandatory. |
| FK | Foreign key; references a key of a related entity. |
| AK | Alternate candidate key; mandatory and unique, but not the selected primary key. |
| PK, FK | Attribute participates in a primary key and also references another entity. |
| Required = Yes | NOT NULL in the physical design, including primary-key columns. |
| Required = No | Nullable when unknown or not applicable, subject to business rules. |
| Individually unique = Yes | The attribute identifies a unique value under its specified comparison policy. Country and category names are compared after trimming and case normalization. |
| Individually unique = No | No individual uniqueness constraint is specified; composite uniqueness may still apply. |
| Logical domain | Semantic category of valid values. |
| PostgreSQL type | Physical storage type selected in HF-33. |
| Default / generation | None means no explicit DEFAULT. Identity (ALWAYS) means GENERATED ALWAYS AS IDENTITY. |
| BR / OD | Rule or decision-register identifier in business-rules.md. |
| Logical exercise / design | An attribute-level assumption or structural choice made during modeling, rather than a separately numbered business rule. |

All identifiers use English snake_case. Identifier domains used in referencing columns must be compatible with their referenced keys. Telephone numbers, extensions and postal codes are textual identifiers, not numeric measurements. NULL, zero and empty text are distinct. Required text must be nonblank; absent optional text is NULL. Country and category names are unique after trimming and case normalization (OD-008).

## 3. Entity inventory

| Entity | Classification | Grain | Attributes |
| --- | --- | --- | ---: |
| `countries` | Reference Data | One country or territory in the reference catalog. | 2 |
| `categories` | Reference Data | One product category. | 3 |
| `customers` | Master Data | One registered customer. | 10 |
| `employees` | Master Data | One registered employee. | 15 |
| `shippers` | Master Data | One shipping company. | 4 |
| `suppliers` | Master Data | One supplier. | 4 |
| `products` | Master Data | One registered product. | 7 |
| `orders` | Transactional Data | One customer order. | 13 |
| `order_details` | Transactional Data | One individual line of an order, including repeated products on distinct lines. | 6 |
| `employee_supervisors` | Associative Entity | One directed employee-supervisor association. | 2 |
| `product_suppliers` | Associative Entity | One association between a product and a supplier. | 2 |
| `order_shippers` | Transactional Data / Associative Entity | One association between an order and a shipping company. | 2 |

**Model totals:** 12 tables, 70 attributes (counted per table), 12 primary keys, 2 alternate keys, and 16 foreign-key relationships. Three primary keys are composite; eight are surrogate and one is natural.

## 4. Attribute definitions

### 4.1. `countries`

**Classification:** Reference Data  
**Purpose:** Provide a common geographic reference for registrations and delivery destinations.  
**Data grain:** One country or territory in the reference catalog.  
**Primary key:** `country_code`  
**Candidate keys:** `country_code`; `country_name`  
**Alternate keys:** `country_name`

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `country_code` | Stable code identifying a country or territory in the catalog. | Country code | `VARCHAR(3)` | Yes | None | PK | Yes | BR-060; OD-008 |
| `country_name` | Canonical display name of the country or territory. | Name text | `TEXT` | Yes | None | AK | Yes | BR-060; OD-008 |

**Design notes:** The natural key is used by all geographic foreign keys. The country code uses ISO 3166-1 alpha-3 in VARCHAR(3), with exactly three uppercase ASCII letters. Controlled reference loading verifies actual code membership. Code changes require a controlled migration. Name uniqueness is case-insensitive after trimming, enforced by a unique expression index under OD-008. Do not infer citizenship, tax jurisdiction or shipping rates from this reference alone.

### 4.2. `categories`

**Classification:** Reference Data  
**Purpose:** Classify products into business-defined categories.  
**Data grain:** One product category.  
**Primary key:** `category_id`  
**Candidate keys:** `category_id`; `category_name`  
**Alternate keys:** `category_name`

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `category_id` | Independent identifier of the category. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `category_name` | Canonical name of the category. | Name text | `TEXT` | Yes | None | AK | Yes | BR-061; OD-008 |
| `description` | Optional explanation of the category and its scope. | Descriptive text | `TEXT` | No | None | None | No | Logical exercise |

**Design notes:** A category has at least one product in a valid business state (BR-014), and each product belongs to exactly one category (BR-013). A populated category cannot be deleted (BR-055). Creation and reclassification must preserve minimum participation in the final committed state (OD-003); a foreign key alone does not guarantee the minimum child count. The category name is unique after trimming and case normalization.

### 4.3. `customers`

**Classification:** Master Data  
**Purpose:** Store customer registration, contact and address information.  
**Data grain:** One registered customer.  
**Primary key:** `customer_id`  
**Candidate keys:** `customer_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `customer_id` | Independent identifier of the customer. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `customer_name` | Registered customer or business name. | Name text | `TEXT` | Yes | None | None | No | BR-003; logical exercise |
| `contact_name` | Name of the customer contact person. | Name text | `TEXT` | No | None | None | No | Logical exercise |
| `contact_title` | Role or job title of the customer contact. | Role text | `TEXT` | No | None | None | No | Logical exercise |
| `phone` | Customer contact telephone number. | Telephone text | `TEXT` | Yes | None | None | No | BR-005 |
| `address` | Registered street address of the customer. | Address text | `TEXT` | No | None | None | No | Logical exercise |
| `city` | City of the registered address. | Place name | `TEXT` | No | None | None | No | Logical exercise |
| `region` | State, province or comparable administrative region. | Place name | `TEXT` | No | None | None | No | Logical exercise |
| `country_code` | Country associated with the customer registration. | Country code | `VARCHAR(3)` | Yes | None | FK → `countries.country_code` | No | BR-004 |
| `postal_code` | Postal or ZIP code of the registered address. | Postal code text | `TEXT` | No | None | None | No | Logical exercise |

**Design notes:** Names may repeat and telephone numbers may be shared. The contact-person structure follows the commercial customer interpretation adopted during logical modeling; formal individual/business classification is outside the current model. A customer may have no orders (BR-001). Historical orders retain their own delivery destination (BR-006, BR-039). Customers with historical orders must not be deleted (BR-053).

### 4.4. `employees`

**Classification:** Master Data  
**Purpose:** Store employee identity, employment, contact and geographic information.  
**Data grain:** One registered employee.  
**Primary key:** `employee_id`  
**Candidate keys:** `employee_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `employee_id` | Independent identifier of the employee. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `first_name` | Given name of the employee. | Name text | `TEXT` | Yes | None | None | No | Logical exercise |
| `last_name` | Family name of the employee. | Name text | `TEXT` | Yes | None | None | No | Logical exercise |
| `job_title` | Current job title of the employee. | Role text | `TEXT` | Yes | None | None | No | Logical exercise |
| `is_ceo` | Indicates whether the employee holds the current CEO role. | Boolean role flag | `BOOLEAN` | Yes | `FALSE` | None | No | BR-010, BR-062, BR-068; OD-009 |
| `birth_date` | Employee date of birth. | Calendar date | `DATE` | Yes | None | None | No | BR-011 to BR-012 |
| `hire_date` | Date on which the employee was hired. | Calendar date | `DATE` | Yes | None | None | No | BR-011 to BR-012 |
| `termination_date` | Effective employment termination date; absent for an active employee. Scheduled future terminations are outside scope. | Effective calendar date | `DATE` | No | None | None | No | BR-054; NR-001 |
| `address` | Employee registered street address. | Address text | `TEXT` | No | None | None | No | Logical exercise |
| `city` | City of the registered address. | Place name | `TEXT` | No | None | None | No | Logical exercise |
| `region` | State, province or comparable administrative region. | Place name | `TEXT` | No | None | None | No | Logical exercise |
| `country_code` | Country associated with the employee registration. | Country code | `VARCHAR(3)` | Yes | None | FK → `countries.country_code` | No | BR-049 |
| `postal_code` | Postal or ZIP code of the registered address. | Postal code text | `TEXT` | No | None | None | No | Logical exercise |
| `phone` | Employee contact telephone number. | Telephone text | `TEXT` | No | None | None | No | Logical exercise |
| `phone_extension` | Telephone extension, if applicable. | Telephone extension text | `TEXT` | No | None | None | No | Logical exercise |

**Design notes:** Hiring must not precede birth; age at hiring must be at least 16 under the fictional business rule. Former employees are retained and their effective termination date is recorded (BR-054; NR-001). Active status is derived as `termination_date IS NULL`; no independent status Boolean is stored. Effective termination must not precede hiring or be scheduled in the future. Temporary inactivity, scheduled departures and rehiring are outside scope. New order assignments and current reporting links require active employees. No direct supervisor FK is stored here. Supervisor associations reside in employee_supervisors. The CEO flag is independent of job_title and derived employment status. A partial unique index restricts rows with is_ceo = TRUE to at most one; a final-state check ensures exactly one CEO when active employees exist. CEO must be active (OD-009).

### 4.5. `shippers`

**Classification:** Master Data  
**Purpose:** Store shipping company registration and contact information.  
**Data grain:** One shipping company.  
**Primary key:** `shipper_id`  
**Candidate keys:** `shipper_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `shipper_id` | Independent identifier of the shipping company. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `shipper_name` | Registered or trading name of the shipping company. | Name text | `TEXT` | Yes | None | None | No | Logical exercise |
| `country_code` | Country associated with the shipping company registration. | Country code | `VARCHAR(3)` | Yes | None | FK → `countries.country_code` | No | BR-050 |
| `phone` | Shipping company contact telephone number. | Telephone text | `TEXT` | No | None | None | No | Logical exercise |

**Design notes:** A shipping company may exist without assignments and may serve many orders (BR-040). Its assignments are stored in order_shippers, not directly on orders. No unique constraint on name or telephone is assumed.

### 4.6. `suppliers`

**Classification:** Master Data  
**Purpose:** Store supplier registration and contact information.  
**Data grain:** One supplier.  
**Primary key:** `supplier_id`  
**Candidate keys:** `supplier_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `supplier_id` | Independent identifier of the supplier. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `supplier_name` | Registered or trading name of the supplier. | Name text | `TEXT` | Yes | None | None | No | Logical exercise |
| `country_code` | Country associated with the supplier registration. | Country code | `VARCHAR(3)` | Yes | None | FK → `countries.country_code` | No | BR-059 |
| `phone` | Supplier contact telephone number. | Telephone text | `TEXT` | No | None | None | No | Logical exercise |

**Design notes:** The country relationship was introduced during logical modeling and added to the conceptual model. A supplier must be associated with at least one product (BR-016). Supplier-product links are stored in product_suppliers. Supplier contracts, purchase transactions and historical lot tracing are not modeled. Supplier removal and reassignment must preserve minimum participation in a valid committed state (OD-003, OD-007).

### 4.7. `products`

**Classification:** Master Data  
**Purpose:** Store product catalog, packaging, current selling price and inventory information.  
**Data grain:** One registered product.  
**Primary key:** `product_id`  
**Candidate keys:** `product_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `product_id` | Independent identifier of the product. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `product_name` | Commercial name of the product. | Name text | `TEXT` | Yes | None | None | No | BR-017 |
| `category_id` | Category to which the product belongs. | Category identifier | `INTEGER` | Yes | None | FK → `categories.category_id` | No | BR-013 |
| `unit_price` | Current catalog selling price per commercial unit. | Monetary amount | `NUMERIC(12,2)` | Yes | None | None | No | BR-018; OD-006 |
| `units_in_stock` | Current available quantity in commercial units after allocation of accepted orders. | Non-negative whole-unit count (baseline) | `INTEGER` | Yes | `0` | None | No | BR-019, BR-034; OD-005 |
| `quantity_per_unit` | Optional descriptive packaging or unit-of-sale information. | Packaging description text (baseline) | `TEXT` | No | None | None | No | Logical exercise; OD-008 |
| `is_discontinued` | Indicates whether the product is outside the regular product line. | Boolean status | `BOOLEAN` | Yes | `FALSE` | None | No | BR-020 to BR-021 |

**Design notes:** Catalog unit price must be finite and greater than zero; stock must not be negative. New products default to zero stock and is_discontinued = FALSE. A discontinued product may still be sold subject to stock rules. Each product has at least one supplier (BR-015); links are stored in product_suppliers. A product referenced by historical orders must not be deleted (BR-052). The stock count is a whole-unit available balance. Accepted orders reduce stock, pending edits apply the net allocation difference, and cancellation or eligible deletion restores allocated stock exactly once; dispatch makes no further deduction. Historical sales must use order_details.unit_price, not this catalog value. Total units sold are derived from transaction records; exclude cancelled orders and distinguish accepted demand from dispatched sales.

### 4.8. `orders`

**Classification:** Transactional Data  
**Purpose:** Store order-level sales, responsibility, freight and delivery destination information.  
**Data grain:** One customer order.  
**Primary key:** `order_id`  
**Candidate keys:** `order_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `order_id` | Independent identifier of the order. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | Logical design |
| `customer_id` | Customer who placed the order. | Customer identifier | `INTEGER` | Yes | None | FK → `customers.customer_id` | No | BR-001 to BR-002 |
| `employee_id` | Employee responsible for the order. | Employee identifier | `INTEGER` | Yes | None | FK → `employees.employee_id` | No | BR-007 to BR-008 |
| `order_date` | Calendar date on which the order was placed. | Calendar date | `DATE` | Yes | None | None | No | BR-046; logical exercise |
| `ship_date` | Effective date of full-order dispatch; absent before dispatch and for cancelled orders. | Effective calendar date | `DATE` | No | None | None | No | BR-045 to BR-046, BR-048, BR-067, BR-069; OD-004 |
| `cancel_date` | Effective cancellation date; absent for pending and dispatched orders. | Effective calendar date | `DATE` | No | None | None | No | BR-067, BR-069; OD-007 |
| `freight_cost` | Total freight amount for the order, not a carrier-specific charge. | Non-negative monetary amount | `NUMERIC(12,2)` | Yes | None | None | No | BR-043 to BR-044, BR-048; logical exercise |
| `delivery_recipient` | Name of the person or organization receiving the order. | Name text | `TEXT` | Yes | None | None | No | BR-037; logical exercise |
| `delivery_address` | Street address recorded for this order's delivery. | Address text | `TEXT` | Yes | None | None | No | BR-006, BR-037, BR-039 |
| `delivery_country_code` | Country of the delivery destination. | Country code | `VARCHAR(3)` | Yes | None | FK → `countries.country_code` | No | BR-038, BR-047 |
| `delivery_city` | City recorded for delivery. | Place name | `TEXT` | Yes | None | None | No | BR-037; logical exercise |
| `delivery_region` | State, province or comparable delivery region, when applicable. | Place name | `TEXT` | No | None | None | No | Logical exercise |
| `delivery_postal_code` | Postal or ZIP code recorded for delivery, when applicable. | Postal code text | `TEXT` | No | None | None | No | BR-066; OD-008 |

**Design notes:** An order must have at least one order line and at least one assigned shipper (BR-023, BR-041). Product and carrier FKs are not stored directly here. Freight may be zero but never negative. Dispatch and cancellation dates cannot precede order placement or both be present. All recorded dates are finite and effective rather than future dates. Derived status is pending (both dates absent), dispatched (ship_date present) or cancelled (cancel_date present). Delivery values are a snapshot, independent of later customer-address changes. Full-order dispatch and total freight are recorded, not individual shipment events. Freight, recipient, address, city and country are required; region and postal code are optional. Only pending orders can be edited or exceptionally deleted; dispatched and cancelled records and their dependent lines and carrier assignments are retained (BR-056 to BR-058, BR-066 to BR-069).

### 4.9. `order_details`

**Classification:** Transactional Data  
**Purpose:** Store individual product lines, quantities and historical sale conditions within orders.  
**Data grain:** One individual line of an order, including repeated products on distinct lines.  
**Primary key:** `order_detail_id`  
**Candidate keys:** `order_detail_id`  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `order_detail_id` | Independent identifier of an individual order line. | Surrogate identifier | `INTEGER` | Yes | Identity (ALWAYS) | PK | Yes | BR-024; logical design |
| `order_id` | Order to which the line belongs. | Order identifier | `INTEGER` | Yes | None | FK → `orders.order_id` | No | BR-023, BR-025 |
| `product_id` | Product sold on this individual line. | Product identifier | `INTEGER` | Yes | None | FK → `products.product_id` | No | BR-024 to BR-026 |
| `unit_price` | Unit selling price agreed for this line at the time of sale. | Monetary amount | `NUMERIC(12,2)` | Yes | None | None | No | BR-030, BR-032 to BR-033, BR-051; OD-006 |
| `discount_percentage` | Percentage discount applied to this order line. | Percentage | `NUMERIC(5,2)` | Yes | `0` | None | No | BR-028 to BR-029, BR-031 to BR-033; OD-006 |
| `quantity` | Number of whole commercial units ordered on the line. | Positive whole-unit count | `INTEGER` | Yes | None | None | No | BR-026 to BR-027, BR-034 |

**Design notes:** Neither order_id nor product_id is unique, and their combination must not be unique because repeated product lines are allowed. Quantity must be a positive integer; zero, negative and fractional quantities are prohibited (BR-027). A 100% discount is allowed for a positive quantity and still counts toward stock. The physical baseline uses NUMERIC(5,2) percentage points, 0 to 100 inclusive, defaulting to zero. Transaction unit prices must be finite and positive; all monetary values are in BRL. Net line amounts are rounded to two decimal places before aggregation. Reject nonrepresentable input before numeric conversion; terminal transaction values are protected (OD-006). Historical unit price and discount are stored independently of the catalog. Gross and net line amounts are derived rather than stored. Quantities must be aggregated across repeated lines for stock validation (BR-034). If an order is eligible for deletion, all its lines must be removed (BR-057).

### 4.10. `employee_supervisors`

**Classification:** Associative Entity  
**Purpose:** Represent direct reporting relationships between employees and their supervisors.  
**Data grain:** One directed employee-supervisor association.  
**Primary key:** `employee_id`, `supervisor_id`  
**Candidate keys:** `employee_id`, `supervisor_id` (composite)  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `employee_id` | Employee who reports to the supervisor. | Employee identifier | `INTEGER` | Yes | None | PK, FK → `employees.employee_id` | No | BR-009 to BR-010 |
| `supervisor_id` | Employee who directly supervises the reporting employee. | Employee identifier | `INTEGER` | Yes | None | PK, FK → `employees.employee_id` | No | BR-009 to BR-010 |

**Design notes:** The pair is unique as a composite primary key; neither column is individually unique. Both FKs reference employees in different roles. The CEO has no row in the reporting-employee role; no employee may supervise themselves. Other active employees need at least one active direct supervisor; multiple supervisors are allowed, and direct or indirect cycles are prohibited. The relationship graph is a DAG under BR-010. Current reporting associations involve active employees only; obsolete links are removed as part of effective termination or succession. Historical hierarchy is not stored (OD-007, OD-009). No names, titles or effective dates are stored here.

### 4.11. `product_suppliers`

**Classification:** Associative Entity  
**Purpose:** Represent product sourcing associations.  
**Data grain:** One association between a product and a supplier.  
**Primary key:** `product_id`, `supplier_id`  
**Candidate keys:** `product_id`, `supplier_id` (composite)  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `product_id` | Product available from the associated supplier. | Product identifier | `INTEGER` | Yes | None | PK, FK → `products.product_id` | No | BR-015 |
| `supplier_id` | Supplier associated with the product. | Supplier identifier | `INTEGER` | Yes | None | PK, FK → `suppliers.supplier_id` | No | BR-015 to BR-016 |

**Design notes:** The pair is unique as a composite primary key; neither column is individually unique. A product must have at least one supplier and a supplier at least one product. The association does not identify purchase orders, stock lots, contract periods or procurement prices. Minimum participation must be validated beyond the foreign keys (OD-003).

### 4.12. `order_shippers`

**Classification:** Transactional Data / Associative Entity  
**Purpose:** Represent the shipping companies assigned to a customer order.  
**Data grain:** One association between an order and a shipping company.  
**Primary key:** `order_id`, `shipper_id`  
**Candidate keys:** `order_id`, `shipper_id` (composite)  
**Alternate keys:** None

| Attribute | Description | Logical domain | PostgreSQL type | Required | Default / generation | Key / reference | Individually unique | Rule / basis |
| --- | --- | --- | --- | :---: | --- | --- | :---: | --- |
| `order_id` | Order assigned to the associated shipping company. | Order identifier | `INTEGER` | Yes | None | PK, FK → `orders.order_id` | No | BR-041 to BR-042 |
| `shipper_id` | Shipping company assigned to the order. | Shipper identifier | `INTEGER` | Yes | None | PK, FK → `shippers.shipper_id` | No | BR-040 to BR-042 |

**Design notes:** The pair is unique as a composite primary key; neither column is individually unique. Every order needs at least one association; a shipper may have none. This represents carrier assignment, not an individual shipment, parcel or dispatch event (BR-048). An eligible deleted order cascades to its carrier assignments under the HF-33 referential design (BR-058). Cancellation retains carrier assignments; exceptional pending-order deletion removes them and restores allocated stock in the same transaction.

## 5. Relationship and participation inventory

The following table expresses the multiplicity at each end of the relationship. Each child row refers to exactly one parent. Parent participation may be optional or mandatory depending on the business rule. Identifying relationships contribute the foreign key to the child primary key.

| Parent key | Child foreign key | Parent per child | Children per parent | Relationship type | Rule / basis |
| --- | --- | :---: | :---: | --- | --- |
| `countries.country_code` | `customers.country_code` | 1..1 | 0..N | Non-identifying | BR-004 |
| `countries.country_code` | `employees.country_code` | 1..1 | 0..N | Non-identifying | BR-049 |
| `countries.country_code` | `shippers.country_code` | 1..1 | 0..N | Non-identifying | BR-050 |
| `countries.country_code` | `suppliers.country_code` | 1..1 | 0..N | Non-identifying | BR-059 |
| `countries.country_code` | `orders.delivery_country_code` | 1..1 | 0..N | Non-identifying | BR-038 |
| `customers.customer_id` | `orders.customer_id` | 1..1 | 0..N | Non-identifying | BR-001 to BR-002 |
| `employees.employee_id` | `orders.employee_id` | 1..1 | 0..N | Non-identifying | BR-007 to BR-008 |
| `categories.category_id` | `products.category_id` | 1..1 | 1..N | Non-identifying | BR-013 to BR-014 |
| `orders.order_id` | `order_details.order_id` | 1..1 | 1..N | Non-identifying | BR-023, BR-025 |
| `products.product_id` | `order_details.product_id` | 1..1 | 0..N | Non-identifying | BR-022, BR-025 |
| `employees.employee_id` | `employee_supervisors.employee_id` | 1..1 | 0..N (conditional) | Identifying | BR-009 to BR-010 |
| `employees.employee_id` | `employee_supervisors.supervisor_id` | 1..1 | 0..N | Identifying | BR-009 to BR-010 |
| `products.product_id` | `product_suppliers.product_id` | 1..1 | 1..N | Identifying | BR-015 |
| `suppliers.supplier_id` | `product_suppliers.supplier_id` | 1..1 | 1..N | Identifying | BR-015 to BR-016 |
| `orders.order_id` | `order_shippers.order_id` | 1..1 | 1..N | Identifying | BR-041 to BR-042 |
| `shippers.shipper_id` | `order_shippers.shipper_id` | 1..1 | 0..N | Identifying | BR-040 |

The general 0..N reporting multiplicity is restricted by BR-010: zero direct supervisors for the CEO and one or more active supervisors for other active employees; former employees have no current reporting links. Foreign keys validate child-to-parent references but do not guarantee a minimum child count or an acyclic hierarchy. All 16 foreign keys use ON UPDATE RESTRICT; deletion uses RESTRICT except orders to order_details and orders to order_shippers, which use CASCADE after order deletion is authorized.

## 6. Cross-entity validation and lifecycle requirements

| Topic | Expected logical behavior | Rule / decision |
| --- | --- | --- |
| Minimum participation | A valid order has lines and carriers; products have suppliers, and categories and suppliers cannot remain unassociated. Validate the final committed state of atomic changes. | BR-014 to BR-016, BR-023, BR-035, BR-041, BR-070; OD-003 |
| Organizational hierarchy | One active CEO if active employees exist; CEO has no supervisor. Other active employees require active supervision; current links cannot involve former employees, self-references or cycles. | BR-009 to BR-010, BR-062, BR-068; OD-001, OD-007, OD-009 |
| Employment dates and status | Hire at age 16 or older; finite effective dates in order, no future dates. Retain former employees; derive active employment from termination_date. Rehiring is outside scope. | BR-011 to BR-012, BR-054, BR-067 |
| Catalog and inventory | Positive finite catalog price, non-negative whole-unit available stock; discontinued products may be sold with sufficient stock. | BR-018 to BR-021 |
| Order quantities | Positive whole units; aggregate repeated product lines before validating stock. Deduct at acceptance, adjust pending edits and restore once on cancellation/eligible deletion. Prevent concurrent over-allocation. | BR-024 to BR-027, BR-034 to BR-036, BR-064; OD-005 |
| Sales pricing | Positive finite BRL prices, percentage discount from 0 to 100; round net line amounts before summation. Validate raw input without silent coercion. | BR-028 to BR-033, BR-051, BR-063 to BR-064; OD-006 |
| Delivery | Preserve order destination; allow international destinations without postal code; non-negative freight, full-order dispatch only. | BR-006, BR-037 to BR-039, BR-043 to BR-048, BR-066; OD-004 |
| Order lifecycle | Derive pending/dispatched/cancelled from event dates; dates cannot both be present. Only pending orders may be edited or transition; terminal orders and their facts are retained. | BR-056, BR-067, BR-069; OD-007 |
| Historical retention | Protect referenced customers and products, populated categories, terminal orders and former employees. | BR-052 to BR-058 |
| Eligible order deletion | Validate exceptional pending deletion, return allocated stock once and cascade to lines and carrier assignments in the same transaction. | BR-036, BR-057 to BR-058; OD-005, OD-007 |
| Text and reference domains | Nonblank mandatory text, NULL for missing optional text, approved country codes and case-insensitive trimmed country/category name uniqueness. | BR-060 to BR-061, BR-065 to BR-066; OD-008 |

These are expected behaviors, not evidence of enforcement. See [Physical Design](physical-design.md) for the 14 specific check conditions and [Implementation Decisions](implementation-decisions.md) for the transactional enforcement strategy. Exact locking, permissions and validation code remain implementation work.

## 7. Derived values and intentionally separated facts

| Value / fact | Source or storage approach | Rationale |
| --- | --- | --- |
| Current product price | `products.unit_price` | Current catalog value, not a historical sale price. |
| Transaction unit price | `order_details.unit_price` | Preserves the agreed price of a specific sale line. |
| Gross line amount | Quantity multiplied by transaction unit price | Derived; no stored subtotal in the current model. |
| Net line amount | Gross amount reduced by the percentage discount | Derived as gross amount multiplied by (1 - discount_percentage / 100), rounded to two decimal places in BRL. |
| Order merchandise total | Sum of rounded net line amounts | Derived; order-level freight is separate. |
| Order total | Merchandise total plus freight_cost | Derived; freight is added once. Taxes are out of scope. |
| Units sold | Aggregate quantities of qualifying transaction lines | Derived from qualifying non-cancelled transaction lines. Distinguish accepted demand from dispatched sales; not stored in products. |
| Registered versus delivery address | `customers` registration attributes versus `orders.delivery_*` | Different facts at different grains; preserve historical destinations. |
| Employment status | `employees.termination_date IS NULL` | Derived under BR-054 and NR-001; no independently stored active-status Boolean. |
| Order status | Presence of ship_date or cancel_date | Pending when both dates are NULL, dispatched when ship_date is present, cancelled when cancel_date is present. |

## 8. Implementation handoff

The policies in the [decision register](business-rules.md#12-decision-register-resolved-and-outstanding-items) are resolved at the design level. See [Implementation Decisions](implementation-decisions.md) for the rationale and deferred implementation work. The dictionary does not prescribe the full SQL implementation.

The requirements that stored quantities be positive and original inputs be whole numbers are distinct. Validate the input before conversion to INTEGER. Monetary input must also be validated prior to conversion to fixed-precision NUMERIC. Protect cross-row and concurrent operations using controlled writes, final-state validation and an appropriate concurrency strategy.

## 9. Review summary

| Item | Count |
| --- | ---: |
| Tables | 12 |
| Attributes | 70 |
| Required attributes | 49 |
| Nullable attributes | 21 |
| Primary keys | 12 |
| Foreign keys | 16 |
| Alternate keys | 2 |
| Composite primary keys | 3 |
| Identity columns | 8 |
| Explicit defaults | 4 |
| Baseline check conditions | 14 |

The specification retains NR-001, the normalized structure and the rule identifiers from the logical model. HF-35 reconciles the dictionary with the revised logical and physical model specifications. No DDL or test scripts have been executed.
