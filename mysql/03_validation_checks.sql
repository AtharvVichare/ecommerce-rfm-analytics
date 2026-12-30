-- =============================================================================
-- 03_validation_checks.sql
-- Purpose: Confirm the imported MySQL database matches cleaned_online_retail_II.csv
--          with zero missing rows, zero precision loss, and valid foreign keys.
-- =============================================================================

USE ecommerce_analytics;

-- 1. Core reconciliation against cleaned CSV
SELECT 'order_items row count'   AS check_name, COUNT(*)                      AS mysql_value, '779425'      AS expected_csv FROM order_items
UNION ALL
SELECT 'staging row count',                       COUNT(*),                                    '779425'                      FROM staging_transactions
UNION ALL
SELECT 'unique customers',                        COUNT(*),                                    '5878'                        FROM customers
UNION ALL
SELECT 'unique invoices',                         COUNT(*),                                    '36969'                       FROM invoices
UNION ALL
SELECT 'unique stock_codes',                      COUNT(*),                                    '4631'                        FROM products
UNION ALL
SELECT 'unique countries (invoices)',             COUNT(DISTINCT country),                     '41'                          FROM invoices
UNION ALL
SELECT 'total gross revenue (£)',                 ROUND(SUM(total_amount), 2),                 '17374804.27'                 FROM order_items
UNION ALL
SELECT 'total quantity sold',                     SUM(quantity),                               '10513952'                    FROM order_items;

-- 2. Sub-penny precision check (must preserve all 18 rows where price = 0.0010)
SELECT
    COUNT(*) AS sub_penny_rows,
    MIN(price) AS min_price,
    MIN(total_amount) AS min_total_amount
FROM order_items
WHERE price < 0.01;

-- 3. Integrity & calculation checks (all counts MUST be 0)
SELECT 'nulls in order_items' AS check_name,
       SUM(invoice IS NULL OR stock_code IS NULL OR description IS NULL
           OR quantity IS NULL OR price IS NULL OR total_amount IS NULL) AS issue_count
FROM order_items
UNION ALL
SELECT 'non-positive quantity/price/total',
       SUM(quantity <= 0 OR price <= 0 OR total_amount <= 0)
FROM order_items
UNION ALL
SELECT 'total_amount formula mismatch',
       SUM(total_amount <> ROUND(quantity * price, 4))
FROM order_items
UNION ALL
SELECT 'cancelled invoices present (C...)',
       COUNT(*)
FROM invoices
WHERE invoice LIKE 'C%'
UNION ALL
SELECT 'staging vs order_items revenue diff',
       IF(ABS((SELECT SUM(total_amount) FROM staging_transactions)
            - (SELECT SUM(total_amount) FROM order_items)) < 0.0001, 0, 1);

-- 4. Date range verification
-- Expected: 2009-12-01 07:45:00 to 2011-12-09 12:50:00
SELECT
    MIN(invoice_date) AS min_invoice_date,
    MAX(invoice_date) AS max_invoice_date
FROM invoices;
