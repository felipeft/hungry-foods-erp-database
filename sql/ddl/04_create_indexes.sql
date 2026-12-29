-- HF-45: Create initial database indexes

BEGIN;

-- 1. Unique expression indexes

CREATE UNIQUE INDEX uq_countries_name
    ON erp.countries (
        LOWER(BTRIM(country_name) COLLATE pg_catalog."und-x-icu")
    );

CREATE UNIQUE INDEX uq_categories_name
    ON erp.categories (
        LOWER(BTRIM(category_name) COLLATE pg_catalog."und-x-icu")
    );


-- 2. Priority foreign key indexes

-- products
CREATE INDEX idx_products_category_id
    ON erp.products (category_id);

-- orders
CREATE INDEX idx_orders_customer_id
    ON erp.orders (customer_id);

CREATE INDEX idx_orders_employee_id
    ON erp.orders (employee_id);

-- order_details
CREATE INDEX idx_order_details_order_id
    ON erp.order_details (order_id);

CREATE INDEX idx_order_details_product_id
    ON erp.order_details (product_id);

-- employee_supervisors
CREATE INDEX idx_employee_supervisors_supervisor_id
    ON erp.employee_supervisors (supervisor_id);

-- product_suppliers
CREATE INDEX idx_product_suppliers_supplier_id
    ON erp.product_suppliers (supplier_id);

-- order_shippers
CREATE INDEX idx_order_shippers_shipper_id
    ON erp.order_shippers (shipper_id);

COMMIT;