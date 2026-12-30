-- =============================================================================
-- 01_create_database_and_schema.sql
-- E-commerce Customer Analytics Project (UCI Online Retail II)
-- Purpose: Create the `ecommerce_analytics` database and relational schema.
-- Engine : MySQL 8.0+ (InnoDB for transactions & foreign key integrity)
-- =============================================================================

-- 1. Create database using utf8mb4 for full Unicode character support
CREATE DATABASE IF NOT EXISTS ecommerce_analytics
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE ecommerce_analytics;

-- Drop tables in reverse dependency order if re-running from scratch
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS invoices;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS staging_transactions;

-- =============================================================================
-- 2. Staging Table (Mirrors cleaned_online_retail_II.csv 1:1 for bulk loading)
--    Using DECIMAL(10,4) for price and DECIMAL(12,4) for total_amount prevents
--    loss of precision on the 18 sub-penny rows (price = 0.0010).
-- =============================================================================
CREATE TABLE staging_transactions (
    invoice      VARCHAR(20)    NOT NULL,
    stock_code   VARCHAR(20)    NOT NULL,
    description  VARCHAR(255)   NOT NULL,
    quantity     INT            NOT NULL,
    invoice_date DATETIME       NOT NULL,
    price        DECIMAL(10,4)  NOT NULL,
    customer_id  INT            NOT NULL,
    country      VARCHAR(100)   NOT NULL,
    total_amount DECIMAL(12,4)  NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =============================================================================
-- 3. Dimension Table: customers (1 row per unique customer)
-- =============================================================================
CREATE TABLE customers (
    customer_id     INT          NOT NULL,
    primary_country VARCHAR(100) NOT NULL,
    PRIMARY KEY (customer_id),
    INDEX idx_customers_country (primary_country)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =============================================================================
-- 4. Dimension Table: products (1 row per unique stock_code)
--    canonical_description stores the most frequently occurring description
--    (595 stock codes have >1 minor text variant in the raw retail logs).
--    is_physical_product = 1 for standard 5-digit SKUs, 0 for service/fee codes
--    (e.g., POST, M, C2, ADJUST, BANK CHARGES, DOT, D).
-- =============================================================================
CREATE TABLE products (
    stock_code            VARCHAR(20)  NOT NULL,
    canonical_description VARCHAR(255) NOT NULL,
    is_physical_product   TINYINT(1)   NOT NULL DEFAULT 1,
    PRIMARY KEY (stock_code),
    INDEX idx_products_physical (is_physical_product)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =============================================================================
-- 5. Header Fact Table: invoices (1 row per unique order / invoice)
-- =============================================================================
CREATE TABLE invoices (
    invoice      VARCHAR(20)  NOT NULL,
    customer_id  INT          NOT NULL,
    invoice_date DATETIME     NOT NULL,
    country      VARCHAR(100) NOT NULL,
    PRIMARY KEY (invoice),
    INDEX idx_invoices_customer (customer_id),
    INDEX idx_invoices_date (invoice_date),
    INDEX idx_invoices_country (country),
    CONSTRAINT fk_invoices_customer
        FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =============================================================================
-- 6. Line-Item Fact Table: order_items (779,425 rows matching cleaned CSV)
--    Retains the exact historical `description` used on that invoice line.
-- =============================================================================
CREATE TABLE order_items (
    order_item_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    invoice       VARCHAR(20)     NOT NULL,
    stock_code    VARCHAR(20)     NOT NULL,
    description   VARCHAR(255)    NOT NULL,
    quantity      INT             NOT NULL,
    price         DECIMAL(10,4)   NOT NULL,
    total_amount  DECIMAL(12,4)   NOT NULL,
    PRIMARY KEY (order_item_id),
    INDEX idx_items_invoice (invoice),
    INDEX idx_items_stock_code (stock_code),
    CONSTRAINT fk_items_invoice
        FOREIGN KEY (invoice) REFERENCES invoices (invoice)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_items_product
        FOREIGN KEY (stock_code) REFERENCES products (stock_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT chk_items_qty_pos   CHECK (quantity > 0),
    CONSTRAINT chk_items_price_pos CHECK (price > 0),
    CONSTRAINT chk_items_total_pos CHECK (total_amount > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
