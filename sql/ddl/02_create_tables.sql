-- Create tables

-- 1. Reference Data Tables

-- countries
CREATE TABLE erp.countries (
    country_code VARCHAR(3) NOT NULL,
    country_name TEXT NOT NULL,

    CONSTRAINT pk_countries
        PRIMARY KEY (country_code),

    CONSTRAINT chk_countries_code_format
        CHECK (country_code COLLATE "C" ~ '^[A-Z]{3}$')
);

-- categories
CREATE TABLE erp.categories (
    category_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    category_name TEXT NOT NULL,
    description TEXT,

    CONSTRAINT pk_categories
        PRIMARY KEY (category_id)
);


-- 2. Master Data Tables

-- customers
CREATE TABLE erp.customers (
    customer_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    customer_name TEXT NOT NULL,
    contact_name TEXT,
    contact_title TEXT,
    phone TEXT NOT NULL,
    address TEXT,
    city TEXT,
    region TEXT,
    country_code VARCHAR(3) NOT NULL,
    postal_code TEXT,

    CONSTRAINT pk_customers
        PRIMARY KEY (customer_id)
);

-- employees
CREATE TABLE erp.employees (
    employee_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    job_title TEXT NOT NULL,
    is_ceo BOOLEAN NOT NULL DEFAULT FALSE,
    birth_date DATE NOT NULL,
    hire_date DATE NOT NULL,
    termination_date DATE,
    address TEXT,
    city TEXT,
    region TEXT,
    country_code VARCHAR(3) NOT NULL,
    postal_code TEXT,
    phone TEXT,
    phone_extension TEXT,

    CONSTRAINT pk_employees
        PRIMARY KEY (employee_id),

    CONSTRAINT chk_employees_minimum_hire_age
    CHECK (
        isfinite(birth_date)
        AND isfinite(hire_date)
        AND hire_date >= birth_date + INTERVAL '16 years'
    ),

    CONSTRAINT chk_employees_termination_date
        CHECK (
            termination_date IS NULL
            OR (
                isfinite(termination_date)
                AND termination_date >= hire_date
            )
        ),

    CONSTRAINT chk_employees_ceo_active
        CHECK (is_ceo = FALSE OR termination_date IS NULL)
);

-- shippers
CREATE TABLE erp.shippers (
    shipper_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    shipper_name TEXT NOT NULL,
    country_code VARCHAR(3) NOT NULL,
    phone TEXT,

    CONSTRAINT pk_shippers
        PRIMARY KEY (shipper_id)
);

-- suppliers
CREATE TABLE erp.suppliers (
    supplier_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    supplier_name TEXT NOT NULL,
    country_code VARCHAR(3) NOT NULL,
    phone TEXT,

    CONSTRAINT pk_suppliers
        PRIMARY KEY (supplier_id)
);

-- products
CREATE TABLE erp.products (
    product_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    product_name TEXT NOT NULL,
    category_id INTEGER NOT NULL,
    unit_price NUMERIC(12, 2) NOT NULL,
    units_in_stock INTEGER NOT NULL DEFAULT 0,
    quantity_per_unit TEXT,
    is_discontinued BOOLEAN NOT NULL DEFAULT FALSE,

    CONSTRAINT pk_products
        PRIMARY KEY (product_id),
    
    CONSTRAINT chk_products_unit_price
    CHECK (
        unit_price > 0
        AND unit_price <> 'NaN'::NUMERIC
    ),

    CONSTRAINT chk_products_units_in_stock
        CHECK (units_in_stock >= 0)
);

-- 3. Transaction Data Tables

-- orders
CREATE TABLE erp.orders (
    order_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    customer_id INTEGER NOT NULL,
    employee_id INTEGER NOT NULL,
    order_date DATE NOT NULL,
    ship_date DATE,
    cancel_date DATE,
    freight_cost NUMERIC(12, 2) NOT NULL,
    delivery_recipient TEXT NOT NULL,
    delivery_address TEXT NOT NULL,
    delivery_country_code VARCHAR(3) NOT NULL,
    delivery_city TEXT NOT NULL,
    delivery_region TEXT,
    delivery_postal_code TEXT,

    CONSTRAINT pk_orders
        PRIMARY KEY (order_id),

    CONSTRAINT chk_orders_freight_cost
        CHECK (
            freight_cost >= 0
            AND freight_cost <> 'NaN'::NUMERIC
        ),  

    CONSTRAINT chk_orders_ship_date
        CHECK (
            isfinite(order_date)
            AND (
                ship_date IS NULL
                OR (
                    isfinite(ship_date)
                    AND ship_date >= order_date
                )
            )
        ),

    CONSTRAINT chk_orders_cancel_date
        CHECK (
            cancel_date IS NULL
            OR (
                isfinite(cancel_date)
                AND cancel_date >= order_date
            )
        ),

    CONSTRAINT chk_orders_terminal_dates
        CHECK (
            ship_date IS NULL
            OR cancel_date IS NULL
        )
);

-- order_details
CREATE TABLE erp.order_details (
    order_detail_id INTEGER GENERATED ALWAYS AS IDENTITY NOT NULL,
    order_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,
    unit_price NUMERIC(12, 2) NOT NULL,
    discount_percentage NUMERIC(5, 2) NOT NULL DEFAULT 0,
    quantity INTEGER NOT NULL,

    CONSTRAINT pk_order_details
        PRIMARY KEY (order_detail_id),

    CONSTRAINT chk_order_details_unit_price
        CHECK (
            unit_price > 0
            AND unit_price <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_order_details_discount 
        CHECK (
            discount_percentage >= 0
            AND discount_percentage <= 100
            AND discount_percentage <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_order_details_quantity
        CHECK (quantity > 0 )
);

-- 4. Associative Entities

-- employee_supervisors
CREATE TABLE erp.employee_supervisors (
    employee_id INTEGER NOT NULL,
    supervisor_id INTEGER NOT NULL,

    CONSTRAINT pk_employee_supervisors
        PRIMARY KEY (employee_id, supervisor_id),

    CONSTRAINT chk_employee_supervisors_self_reference
        CHECK (employee_id <> supervisor_id)
);

-- product_suppliers
CREATE TABLE erp.product_suppliers ( 
    product_id INTEGER NOT NULL,
    supplier_id INTEGER NOT NULL,

    CONSTRAINT pk_product_suppliers
        PRIMARY KEY (product_id, supplier_id)
); 

-- order_shippers
CREATE TABLE erp.order_shippers (
    order_id INTEGER NOT NULL,
    shipper_id INTEGER NOT NULL,

    CONSTRAINT pk_order_shippers
        PRIMARY KEY (order_id, shipper_id) 
);