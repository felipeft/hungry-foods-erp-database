# Source ERP Model Analysis

**Project:** Hungry Foods – ERP Database  
**Epic:** Database Modeling  
**Task:** Analyze source ERP model  
**Status:** Source analysis completed; business rules and target design pending validation

## 1. Overview

### 1.1. Purpose

This document analyzes the existing ERP data model used as the starting point for the Hungry Foods relational database. Its purpose is to identify the source entities, attributes, keys, relationships, data classifications, structural limitations, and potential improvements before designing a new PostgreSQL database.

The source model is treated as a reference rather than a complete specification. The new model will preserve its relevant business concepts while addressing missing relationships and clarifying ambiguous requirements.

### 1.2. Source and scope

The source is the single-page document `Modelagem ERP.pdf`, titled *Relações de ERP_SUPREMEATS*, dated August 4, 2022. It contains eight entities and nine explicitly depicted relationships, covering customer and employee records, products, product categories, orders, order details, shipping companies, and countries.

This analysis is based on the visual diagram, not on an existing database instance, DDL scripts, or sample records. As a result, key definitions are inferred from attribute names and relationship endpoints where necessary. The diagram alone does not establish the full set of enforced database constraints or business rules.

The target project uses English identifiers and documentation, following [Project Conventions](conventions.md). The names proposed below are preliminary and do not constitute the final logical or physical model.

### 1.3. Analysis objectives

- Inventory the source entities and their attributes.
- Identify candidate primary keys and depicted foreign-key relationships.
- Classify entities by the nature and granularity of their data.
- Review relationship cardinalities and identify unspecified optionality.
- Detect missing entities, missing relationships, and ambiguous attributes.
- Evaluate the role of the order-detail entity and historical transaction data.
- Record improvement proposals and unresolved business questions for subsequent modeling tasks.

## 2. Entity Inventory

### 2.1. Entity summary

| Source entity | Proposed name | Purpose | Granularity |
| --- | --- | --- | --- |
| Cliente | `customers` | Store customer and contact information. | One customer |
| Funcionario | `employees` | Store employee and organizational information. | One employee |
| Pedido | `orders` | Store order-level sales and delivery information. | One order |
| Detalhes_Pedido | `order_details` | Store individual product lines within orders. | One order line |
| Produto | `products` | Store product, price, packaging, and inventory-related information. | One product |
| Categoria | `categories` | Classify products into categories. | One product category |
| Transportador | `shippers` | Store shipping company information. | One shipping company |
| Pais | `countries` | Provide a common geographic reference. | One country or territory |

### 2.2. Source attributes and keys

The following inventory preserves the original attribute names. Primary keys listed here are inferred identifiers; the source does not explicitly label all primary-key constraints. Foreign-key candidates without a depicted relationship are identified separately from the relationships shown in the diagram.

| Source entity | Source attributes | Inferred primary key | Foreign keys indicated by the diagram |
| --- | --- | --- | --- |
| Cliente | `ID_Cli`, `Nome_Cli`, `Cont_Cli`, `Cargo_Cli`, `End_Cli`, `Cid_Cli`, `Regiao_Cli`, `CEP_Cli`, `Pais_Cli`, `Tel_Cli` | `ID_Cli` | None shown |
| Funcionario | `ID_Func`, `Sobrenome_Func`, `Nome_Func`, `Cargo_Func`, `Anivers_Func`, `DtaCont_Func`, `End_Func`, `Cidade_Func`, `Regiao_Func`, `CEP_Func`, `Pais_Func`, `Tel_Func`, `Ramal_Func`, `Respondepara_Func` | `ID_Func` | `Pais_Func` |
| Pedido | `ID_Pedido`, `ID_Cli`, `ID_Func`, `Data_Pedido`, `DataEnvio_Pedido`, `ID_Transp`, `Frete`, `Entregapara_Pedido`, `EndEntrega_Pedido`, `PaisEntrega_Pedido`, `CidEntrega_Pedido`, `RegiaoEntrega_pedido`, `CEPentrega_Pedido` | `ID_Pedido` | `ID_Cli`, `ID_Func`, `ID_Transp`, `PaisEntrega_Pedido` |
| Detalhes_Pedido | `ID_DetPed`, `IDProduto_DetPed`, `PrecoUnit_DetPed`, `Qtd_DetPed`, `Desconto_DetPed` | Possible composite key: (`ID_DetPed`, `IDProduto_DetPed`); not confirmed | `ID_DetPed`, `IDProduto_DetPed` |
| Produto | `ID_Produto`, `Nome_Produto`, `Fornec_ID`, `Cat_ID`, `QtdeporUnid_Produto`, `PrUnitario_Produto`, `Estoque_Produto`, `UnidadesemVendas_Produto`, `ForaLinha_Produto` | `ID_Produto` | `Cat_ID` |
| Categoria | `ID_Cat`, `Nome_Cat`, `Descr_Cat` | `ID_Cat` | None shown |
| Transportador | `ID_Transp`, `Nome_Transp`, `Pais_Transp`, `Tel_Transp` | `ID_Transp` | `Pais_Transp` |
| Pais | `Código`, `Nome do país ou território` | `Código` | None shown |

### 2.3. Attribute-level observations

| Source attribute | Observation |
| --- | --- |
| `Cliente.Pais_Cli` | Indicates a customer country, but no relationship to `Pais` is depicted. |
| `Funcionario.Respondepara_Func` | Suggests a reference to another employee, but no self-referencing relationship is depicted. |
| `Produto.Fornec_ID` | Suggests a supplier identifier, but the corresponding entity is absent. |
| `Detalhes_Pedido.ID_DetPed` | Its relationship endpoint indicates a reference to `Pedido.ID_Pedido`; the name does not clearly communicate that role. |
| `Produto.QtdeporUnid_Produto` | May represent packaging or quantity per sales unit; its exact semantics and data type are unspecified. |
| `Produto.UnidadesemVendas_Produto` | The precise meaning of units in sales is not established by the diagram. It must be clarified before implementation. |
| `Produto.ForaLinha_Produto` | Suggests a discontinued-product indicator; allowed values and behavior are not specified. |
| `Detalhes_Pedido.Desconto_DetPed` | Indicates a discount; whether it is a rate, percentage, or monetary amount is unspecified. |
| `Pedido.Frete` | Indicates freight charges; currency, calculation method, and lifecycle are unspecified. |

## 3. Data Classification

Entities are classified according to the role their data plays in the planned ERP database. This classification is an analytical interpretation, not a property explicitly documented in the source.

| Classification | Entities | Rationale |
| --- | --- | --- |
| Reference Data | `countries`, `categories` | Provide standardized geographic and product classification values. |
| Master Data | `customers`, `employees`, `products`, `shippers` | Represent core business entities used by transactional processes. |
| Transactional Data | `orders`, `order_details` | Represent sales events and the individual lines associated with those events. |

The proposed `suppliers` entity would also be classified as master data.

This distinction provides an initial guide for dependency-aware implementation and data population. For example, categories must be available before inserting products that reference them, and orders and products must be available before inserting their dependent order lines. The final execution order will follow the validated foreign keys and nullability rules.

## 4. Relationship Analysis

### 4.1. Relationships depicted in the source

All nine relationships shown in the original diagram have a maximum cardinality of one-to-many (1:N). The direction below runs from the referenced entity to the dependent entity.

| Referenced entity and key | Dependent entity and foreign key | Cardinality |
| --- | --- | --- |
| `Cliente.ID_Cli` | `Pedido.ID_Cli` | 1:N |
| `Funcionario.ID_Func` | `Pedido.ID_Func` | 1:N |
| `Transportador.ID_Transp` | `Pedido.ID_Transp` | 1:N |
| `Pais.Código` | `Pedido.PaisEntrega_Pedido` | 1:N |
| `Pais.Código` | `Funcionario.Pais_Func` | 1:N |
| `Pais.Código` | `Transportador.Pais_Transp` | 1:N |
| `Pedido.ID_Pedido` | `Detalhes_Pedido.ID_DetPed` | 1:N |
| `Produto.ID_Produto` | `Detalhes_Pedido.IDProduto_DetPed` | 1:N |
| `Categoria.ID_Cat` | `Produto.Cat_ID` | 1:N |

These relationships indicate the intended relational structure; they do not prove that corresponding constraints are implemented in an existing database.

### 4.2. Optionality

The diagram provides maximum cardinalities but does not clearly specify minimum participation or column nullability. A one-to-many relationship does not by itself establish that every parent must have a child or that every child must reference a parent.

Examples requiring business-rule validation include whether a product may exist without a category, whether an order may temporarily have no items, and whether a shipping company must be assigned before an order is dispatched.

Minimum cardinalities and mandatory relationships will be established during requirements and logical modeling.

### 4.3. Missing or implied relationships

| Proposed relationship | Rationale | Status |
| --- | --- | --- |
| `countries` → `customers` (1:N) | The customer country attribute should reference the common country list. | Accepted design direction |
| `employees` → `employees` (1:N) | A manager can supervise multiple employees; an employee may have a manager. | Accepted design direction |
| `suppliers` → `products` (1:N) | A supplier entity would resolve the missing reference indicated by `Fornec_ID`. | Supplier entity accepted; cardinality proposed |

The supplier relationship above assumes at most one supplier per product in the initial scope. If the business requires multiple suppliers per product, a many-to-many relationship resolved through a separate association such as `product_suppliers` will be necessary.

### 4.4. Target relationship overview

The following diagram is a preliminary relationship inventory, not the final conceptual, logical, or physical model. Solid arrows represent relationships depicted in the source; dotted arrows represent proposed additions. Arrow labels express maximum cardinality only.

```mermaid
flowchart LR
    countries -->|1:N| employees
    countries -->|1:N| shippers
    countries -->|1:N| orders
    countries -.->|1:N| customers
    employees -.->|1:N manager| employees
    customers -->|1:N| orders
    employees -->|1:N| orders
    shippers -->|1:N| orders
    orders -->|1:N| order_details
    products -->|1:N| order_details
    categories -->|1:N| products
    suppliers -.->|1:N proposed| products
```

## 5. Identified Issues and Design Evaluation

### 5.1. Missing supplier entity

The source includes `Fornec_ID` in `Produto`, but does not include a supplier entity. This prevents the diagram from expressing referential integrity for suppliers or describing supplier information.

The selected design direction is to introduce `suppliers` and associate it with `products`. A single supplier per product is recommended for the initial version to preserve the simplicity of the source model. Whether this is mandatory, and whether multiple suppliers must be supported, remain business decisions.

A supplier-country relationship and supplier attributes may be considered in the requirements phase; they are not part of the original model and are not assumed to be approved.

### 5.2. Orders, products, and the associative entity

An order can contain multiple distinct products, and a product can appear in multiple orders. Therefore, orders and products have a conceptual many-to-many (N:M) relationship.

An alternative considered during this analysis was to remove `order_details` and transfer its attributes into `orders`. That approach would mix two different data grains: the order header and an individual product line.

Consider an illustrative order containing three distinct products:

| Order | Product | Quantity |
| --- | --- | ---: |
| 1001 | Rice | 3 |
| 1001 | Coffee | 2 |
| 1001 | Milk | 5 |

This represents one order, three product lines, and ten units. A single `product_id` in the order header cannot represent all three products. Repeating the order identifier would violate a single-column primary key; assigning different order identifiers would incorrectly represent three orders. Storing multiple product identifiers in one column would make conventional relational integrity and per-product quantities difficult to enforce.

A combined order-and-product table using a composite key would also repeat order-level attributes, such as the customer, order date, and shipping address. Under the usual dependencies, these attributes depend on the order identifier alone, creating partial dependencies and potential Second Normal Form (2NF) violations, as well as update anomalies.

The recommended resolution is to retain `order_details` as an associative entity. It establishes two one-to-many relationships and stores attributes of the order-product association: quantity, transaction unit price, and discount.

The full normalization review is reserved for the dedicated normalization task. This preliminary finding does not establish that the entire source or target model satisfies 3NF.

### 5.3. Order-detail primary key and repeated products

The source does not explicitly establish the primary-key constraint of `Detalhes_Pedido`. Two valid alternatives were identified:

| Alternative | Key | Implication |
| --- | --- | --- |
| Composite primary key | (`order_id`, `product_id`) | Enforces one line per product per order. Both columns can also be foreign keys. |
| Surrogate primary key | `order_detail_id` | Identifies individual lines independently and permits repeated products unless an additional uniqueness constraint prohibits them. |

A surrogate key combined with a unique constraint on (`order_id`, `product_id`) can also enforce the one-line-per-product rule.

For the initial project scope, the proposed default is one line per product per order, with `quantity` representing the number of units of that product and a composite primary key identifying the association. If distinct discounts, batches, packaging, or other line-level requirements justify repeated products, the surrogate-key alternative should be reconsidered.

The final key and repeated-product policy have not yet been explicitly approved and must be confirmed before the logical model is finalized.

### 5.4. Historical unit prices

The source contains `PrUnitario_Produto` in the product entity and `PrecoUnit_DetPed` in the order-detail entity. These fields are interpreted as the current catalog price and the unit price agreed upon for an individual sale, respectively.

For example, a product sold at 15.00 in January may have a catalog price of 22.00 in December. Recalculating the January sale using the December catalog price would produce incorrect historical revenue.

The recommended design preserves both values because they represent distinct business facts. Changes to the catalog price should not retroactively change the unit price recorded for an existing sale. The treatment of subsequent corrections, discounts, and currency must be defined in the requirements phase.

### 5.5. Employee hierarchy

The source attribute `Respondepara_Func` suggests an organizational reporting hierarchy. The selected design direction is to represent this with a nullable self-referencing foreign key, provisionally named `manager_id`, referencing the employee identifier.

An employee without a manager, such as a top-level manager, will have a null manager reference. Additional integrity requirements should prevent employees from referencing themselves and, if a strict hierarchy is required, prevent circular reporting chains. A foreign key alone does not prevent such cycles.

The number of top-level employees and the behavior when a manager leaves the company remain open requirements.

### 5.6. Geographic referential integrity

The source connects countries to employees, shipping companies, and order delivery destinations, but not to customers, despite the presence of `Pais_Cli`.

The selected design direction is to relate customers to the existing `countries` reference entity. This will improve geographic consistency, avoid invalid country references, and support country-level reporting. Standardized country identifiers also provide a foundation for shipping and tax analysis, although country information alone is insufficient to calculate freight or tax obligations.

The country-code format, the scope of supported territories, and the mandatory or optional nature of country references remain to be established.

### 5.7. Customer address versus order delivery address

The source stores customer address attributes separately from order delivery address attributes. This distinction should be preserved.

A customer may request delivery to a different address, such as a workplace or a relative's home. The order must also retain its delivery destination even if the customer's registered address changes later.

The customer address represents current master data; the order delivery address represents the destination associated with a specific transaction. These are different business facts, not automatically a normalization defect. The exact point at which the delivery address becomes historically fixed will be defined in the requirements phase.

### 5.8. Shipment date and order lifecycle

The source contains both `Data_Pedido` and `DataEnvio_Pedido`, but does not specify whether the shipment date is mandatory.

The selected design direction is to permit a null shipment date for orders that have not yet been dispatched. A non-null shipment date should not precede the order date.

Rules concerning shipment assignment, partial shipments, cancellations, and order statuses are not established by the source and should not be inferred as implemented features.

### 5.9. Unspecified physical constraints and attribute semantics

The source diagram does not specify PostgreSQL data types, lengths, precision and scale, identity generation, nullability, default values, unique constraints, check constraints, referential actions, or indexes.

Potential business constraints to investigate include positive order quantities, non-negative prices and freight charges, valid discount ranges, stock rules, and shipment date consistency. These are candidates, not verified source rules. The meaning and maintenance of inventory-related attributes must also be clarified before deciding whether they are stored or derived.

The physical design will follow the project conventions and the validated requirements. Index selection and performance evaluation will be handled in the appropriate later tasks.

## 6. Proposed Improvements and Decision Status

| Design direction | Justification | Status |
| --- | --- | --- |
| Introduce `suppliers` | Resolve the missing supplier entity. | Accepted |
| Associate suppliers with products | Represent product sourcing and enforce referential integrity. | Accepted in principle |
| Limit each product to one supplier initially | Keep the initial model simple. | Proposed; pending confirmation |
| Add an employee self-reference | Represent reporting hierarchies. | Accepted |
| Allow a null manager reference | Represent an employee without a manager. | Accepted |
| Reference countries from customers | Standardize geographic data. | Accepted |
| Retain `order_details` | Preserve separate data grains and resolve the N:M relationship. | Recommended after analysis |
| Use one line per product with a composite key | Enforce product uniqueness within each order. | Proposed; pending confirmation |
| Preserve transaction unit price | Protect historical financial calculations. | Recommended after analysis |
| Preserve order delivery address | Support alternate destinations and historical delivery information. | Accepted; historical rationale documented |
| Allow a null shipment date | Represent orders not yet dispatched. | Accepted |
| Validate shipment date chronology | Prevent a shipment date earlier than the order date. | Proposed constraint |

**Status interpretation:** Accepted means the direction was explicitly selected during the project discussion. Recommended means the analysis supports the direction, but it is not treated as a separately approved business rule. Proposed means a working default or candidate requiring validation. None of these statuses implies that the database has already been implemented.

The preliminary target contains nine entities if the simple supplier relationship is adopted: the original eight plus `suppliers`. A multiple-supplier design would introduce an additional associative entity. These counts are provisional.

## 7. Open Questions and Modeling Limitations

The following questions should be resolved in `Define business rules and requirements` or the subsequent logical and physical modeling tasks, as appropriate.

| Topic | Open question |
| --- | --- |
| Suppliers | Can a product have multiple suppliers? Is a supplier mandatory? Which supplier attributes are needed? |
| Order lines | Can the same product appear more than once in an order? Which key strategy follows from that rule? |
| Order lifecycle | Can an order exist without items while being prepared? When must a shipping company be assigned? |
| Employee hierarchy | Are multiple top-level employees permitted? Must reporting chains be strictly acyclic? |
| Countries | Which country-code standard should be used? Which country references are mandatory? |
| Product categories | Is every product required to belong to exactly one category? |
| Pricing | What currency, precision, and rounding rules apply? How are price corrections handled? |
| Discounts | Are discounts stored as fractions, percentages, or monetary amounts? What values are allowed? |
| Product quantities | Are fractional quantities supported? What does the packaging attribute represent? |
| Inventory | What do stock and units-in-sales represent? Are inventory balances stored, derived, or outside the current scope? |
| Discontinued products | May discontinued products appear in new orders? How are historical references preserved? |
| Shipping | Are partial shipments supported? How are freight amounts and delivery addresses validated? |
| Deletion and updates | Which records may be deleted, and which referential actions preserve historical integrity? |
| Physical implementation | Which data types, nullability rules, defaults, uniqueness constraints, and indexes are appropriate? |

No database instance or source data was available for validating real record uniqueness, functional dependencies, actual null values, or enforced constraints. The analysis is therefore structural and conceptual. No SQL scripts, database objects, or final Draw.io diagrams have been produced as part of this task.

## 8. Conclusion

The original ERP diagram provides a useful starting point for modeling a food distribution company's transactional database. It identifies eight business entities and establishes the main relationships between sales, products, customers, employees, shipping companies, and geographic reference data.

The analysis identified a missing supplier entity, missing customer-country and employee-hierarchy relationships, ambiguity in the order-detail key, and unspecified business and physical constraints. It also established why preserving separate order and order-detail grains, historical sale prices, and transaction-specific delivery addresses is important for relational integrity and reliable analytics.

The next task is **Define business rules and requirements**. It will validate the proposed assumptions, resolve relevant open questions, and establish the business rules that will guide conceptual and logical modeling. The complete normalization review, physical design, and PostgreSQL implementation will occur in their respective tasks.

## 9. Acceptance Criteria Review

| Acceptance criterion | Result |
| --- | --- |
| All source entities and their attributes have been identified. | Documented in Section 2. |
| Existing relationships and cardinalities have been documented. | Documented in Section 4. |
| Potential inconsistencies and missing relationships have been identified. | Documented in Sections 4–6. |
| Open questions and modeling limitations have been documented. | Documented in Section 7. |

The analysis deliverable is ready for review. Repository integration, pull request review, and Jira closure must be completed according to the [Project Conventions](conventions.md).
