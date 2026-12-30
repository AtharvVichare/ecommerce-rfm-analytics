-- =============================================================================
-- 02_import_csv_load_data.sql
-- Purpose: Bulk-load cleaned_online_retail_II.csv into staging_transactions
--          and populate normalized tables (customers, products, invoices,
--          order_items).
--
-- BEFORE RUNNING in MySQL Workbench:
--   1. In Workbench Home -> right-click your connection -> Edit Connection
--      -> Advanced tab -> "Others:" box -> add:  OPT_LOCAL_INFILE=1
--      -> OK, then open the connection.
--   2. Enable server-side local_infile (run once below if allowed).
--   3. Keep forward slashes (/) in the Windows file path below.
-- =============================================================================

USE ecommerce_analytics;

-- Enable local file loading (if you get an access error, skip if already ON)
SET GLOBAL local_infile = 1;

-- Clear staging table in case of re-run
TRUNCATE TABLE staging_transactions;

-- -----------------------------------------------------------------------------
-- Step 1: Fast bulk import of all 779,425 rows (~5–15 seconds)
-- -----------------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'D:/RFM/cleaned_online_retail_II.csv'
INTO TABLE staging_transactions
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
ESCAPED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    invoice,
    stock_code,
    description,
    quantity,
    @invoice_date_str,
    price,
    customer_id,
    country,
    total_amount
)
SET invoice_date = STR_TO_DATE(@invoice_date_str, '%Y-%m-%d %H:%i:%s');

-- Quick check on staging row count (should be 779,425)
SELECT COUNT(*) AS staging_rows FROM staging_transactions;

-- -----------------------------------------------------------------------------
-- Step 2: Populate `customers` (primary_country = customer's most frequent country)
-- -----------------------------------------------------------------------------
INSERT INTO customers (customer_id, primary_country)
SELECT customer_id, country
FROM (
    SELECT
        customer_id,
        country,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY COUNT(*) DESC, country ASC
        ) AS rn
    FROM staging_transactions
    GROUP BY customer_id, country
) ranked
WHERE rn = 1;

-- -----------------------------------------------------------------------------
-- Step 3: Populate `products` (canonical_description = most frequent description)
--         is_physical_product = 1 for standard 5-digit SKUs (+ optional letter suffix)
-- -----------------------------------------------------------------------------
INSERT INTO products (stock_code, canonical_description, is_physical_product)
SELECT
    stock_code,
    description,
    IF(stock_code REGEXP '^[0-9]{5}[A-Za-z]*$', 1, 0) AS is_physical_product
FROM (
    SELECT
        stock_code,
        description,
        ROW_NUMBER() OVER (
            PARTITION BY stock_code
            ORDER BY COUNT(*) DESC, description ASC
        ) AS rn
    FROM staging_transactions
    GROUP BY stock_code, description
) ranked
WHERE rn = 1;

-- -----------------------------------------------------------------------------
-- Step 4: Populate `invoices` (1 row per unique invoice)
-- -----------------------------------------------------------------------------
INSERT INTO invoices (invoice, customer_id, invoice_date, country)
SELECT
    invoice,
    MIN(customer_id)  AS customer_id,
    MIN(invoice_date) AS invoice_date,
    MIN(country)      AS country
FROM staging_transactions
GROUP BY invoice;

-- -----------------------------------------------------------------------------
-- Step 5: Populate `order_items` (all 779,425 line items)
-- -----------------------------------------------------------------------------
INSERT INTO order_items (invoice, stock_code, description, quantity, price, total_amount)
SELECT
    invoice,
    stock_code,
    description,
    quantity,
    price,
    total_amount
FROM staging_transactions;

-- Refresh table statistics for optimal query plans
ANALYZE TABLE customers, products, invoices, order_items;

-- Optional: once Step 3 (03_validation_checks.sql) passes 100%, you may keep
-- staging_transactions for audit or drop it to save disk space:
-- DROP TABLE staging_transactions;
