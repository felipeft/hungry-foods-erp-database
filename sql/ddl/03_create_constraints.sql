-- HF-41: Implement foreign keys and referential actions

-- fk_customers_countries
ALTER TABLE erp.customers
    ADD CONSTRAINT fk_customers_countries
        FOREIGN KEY (country_code)
        REFERENCES erp.countries (country_code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_employees_countries
ALTER TABLE erp.employees
    ADD CONSTRAINT fk_employees_countries
        FOREIGN KEY (country_code)
        REFERENCES erp.countries (country_code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_shippers_countries
ALTER TABLE erp.shippers
    ADD CONSTRAINT fk_shippers_countries
        FOREIGN KEY (country_code)
        REFERENCES erp.countries (country_code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_suppliers_countries
ALTER TABLE erp.suppliers
    ADD CONSTRAINT fk_suppliers_countries
        FOREIGN KEY (country_code)
        REFERENCES erp.countries (country_code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_products_categories
ALTER TABLE erp.products
    ADD CONSTRAINT fk_products_categories
        FOREIGN KEY (category_id)
        REFERENCES erp.categories (category_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_orders_customers
ALTER TABLE erp.orders
    ADD CONSTRAINT fk_orders_customers
        FOREIGN KEY (customer_id)
        REFERENCES erp.customers (customer_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_orders_employees
ALTER TABLE erp.orders
    ADD CONSTRAINT fk_orders_employees
        FOREIGN KEY (employee_id)
        REFERENCES erp.employees (employee_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_orders_countries
ALTER TABLE erp.orders
    ADD CONSTRAINT fk_orders_countries
        FOREIGN KEY (delivery_country_code)
        REFERENCES erp.countries (country_code)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_order_details_orders
ALTER TABLE erp.order_details
    ADD CONSTRAINT fk_order_details_orders
        FOREIGN KEY (order_id)
        REFERENCES erp.orders (order_id)
        ON DELETE CASCADE
        ON UPDATE RESTRICT;

-- fk_order_details_products
ALTER TABLE erp.order_details
    ADD CONSTRAINT fk_order_details_products
        FOREIGN KEY (product_id)
        REFERENCES erp.products (product_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_employee_supervisors_employee
ALTER TABLE erp.employee_supervisors
    ADD CONSTRAINT fk_employee_supervisors_employee
        FOREIGN KEY (employee_id)
        REFERENCES erp.employees (employee_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_employee_supervisors_supervisor
ALTER TABLE erp.employee_supervisors
    ADD CONSTRAINT fk_employee_supervisors_supervisor
        FOREIGN KEY (supervisor_id)
        REFERENCES erp.employees (employee_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_product_suppliers_products
ALTER TABLE erp.product_suppliers
    ADD CONSTRAINT fk_product_suppliers_products
        FOREIGN KEY (product_id)
        REFERENCES erp.products (product_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_product_suppliers_suppliers
ALTER TABLE erp.product_suppliers
    ADD CONSTRAINT fk_product_suppliers_suppliers
        FOREIGN KEY (supplier_id)
        REFERENCES erp.suppliers (supplier_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- fk_order_shippers_orders
ALTER TABLE erp.order_shippers
    ADD CONSTRAINT fk_order_shippers_orders
        FOREIGN KEY (order_id)
        REFERENCES erp.orders (order_id)
        ON DELETE CASCADE
        ON UPDATE RESTRICT;

-- fk_order_shippers_shippers
ALTER TABLE erp.order_shippers
    ADD CONSTRAINT fk_order_shippers_shippers
        FOREIGN KEY (shipper_id)
        REFERENCES erp.shippers (shipper_id)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;