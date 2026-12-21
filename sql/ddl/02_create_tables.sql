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