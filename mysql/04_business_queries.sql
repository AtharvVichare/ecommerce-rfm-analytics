-- =============================================================================
-- 04_business_queries.sql
-- E-commerce Customer Analytics Project (MySQL 8.0+)
-- Purpose: 12 business queries answering key commercial questions before RFM.
-- Note   : All queries read from the normalized tables:
--          customers, products, invoices, order_items.
-- =============================================================================

USE ecommerce_analytics;

-- -----------------------------------------------------------------------------
-- Q1. Top 10 Customers by Revenue
-- Business Purpose: Identify VIP / wholesale accounts driving the largest share
--                   of revenue for key-account retention & service priority.
-- -----------------------------------------------------------------------------
SELECT
    c.customer_id,
    c.primary_country,
    COUNT(DISTINCT i.invoice)                                  AS total_orders,
    SUM(oi.quantity)                                           AS total_units,
    ROUND(SUM(oi.total_amount), 2)                             AS total_revenue,
    ROUND(SUM(oi.total_amount) / COUNT(DISTINCT i.invoice), 2) AS avg_order_value,
    ROUND(SUM(oi.total_amount) * 100.0
          / SUM(SUM(oi.total_amount)) OVER (), 2)              AS pct_of_total_revenue
FROM customers c
JOIN invoices i     ON c.customer_id = i.customer_id
JOIN order_items oi ON i.invoice = oi.invoice
GROUP BY c.customer_id, c.primary_country
ORDER BY total_revenue DESC
LIMIT 10;

-- -----------------------------------------------------------------------------
-- Q2. Repeat vs One-Time Customers
-- Business Purpose: Measure retention health by comparing single-order buyers
--                   against repeat buyers in count, orders, and avg spend.
-- -----------------------------------------------------------------------------
WITH customer_stats AS (
    SELECT
        i.customer_id,
        COUNT(DISTINCT i.invoice) AS order_count,
        SUM(oi.total_amount)      AS total_spend
    FROM invoices i
    JOIN order_items oi ON i.invoice = oi.invoice
    GROUP BY i.customer_id
)
SELECT
    CASE WHEN order_count = 1 THEN 'One-time' ELSE 'Repeat' END AS customer_type,
    COUNT(*)                                                    AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2)          AS pct_of_customers,
    SUM(order_count)                                            AS total_orders,
    ROUND(SUM(total_spend), 2)                                  AS total_revenue,
    ROUND(AVG(total_spend), 2)                                  AS avg_spend_per_customer
FROM customer_stats
GROUP BY customer_type
ORDER BY total_revenue DESC;

-- -----------------------------------------------------------------------------
-- Q3. Monthly Revenue Trends
-- Business Purpose: Track seasonality, active buyers, order volume, and AOV.
--                   Note: 2011-12 is a partial month (Dec 1–9 only).
-- -----------------------------------------------------------------------------
SELECT
    DATE_FORMAT(i.invoice_date, '%Y-%m')                       AS year_month,
    COUNT(DISTINCT i.invoice)                                  AS orders,
    COUNT(DISTINCT i.customer_id)                              AS active_customers,
    SUM(oi.quantity)                                           AS units_sold,
    ROUND(SUM(oi.total_amount), 2)                             AS revenue,
    ROUND(SUM(oi.total_amount) / COUNT(DISTINCT i.invoice), 2) AS avg_order_value
FROM invoices i
JOIN order_items oi ON i.invoice = oi.invoice
GROUP BY DATE_FORMAT(i.invoice_date, '%Y-%m')
ORDER BY year_month;

-- -----------------------------------------------------------------------------
-- Q4. Top-Performing Products (Top 10 Physical Products by Revenue)
-- Business Purpose: Identify core hero SKUs requiring priority inventory.
--                   Filters is_physical_product = 1 to exclude POST/M/ADJUST.
-- -----------------------------------------------------------------------------
SELECT
    p.stock_code,
    p.canonical_description,
    SUM(oi.quantity)                                           AS units_sold,
    COUNT(DISTINCT oi.invoice)                                 AS orders,
    ROUND(SUM(oi.total_amount), 2)                             AS total_revenue,
    ROUND(SUM(oi.total_amount) * 100.0
          / (SELECT SUM(total_amount) FROM order_items), 2)    AS pct_of_total_revenue
FROM products p
JOIN order_items oi ON p.stock_code = oi.stock_code
WHERE p.is_physical_product = 1
GROUP BY p.stock_code, p.canonical_description
ORDER BY total_revenue DESC
LIMIT 10;

-- -----------------------------------------------------------------------------
-- Q5. Country-Wise Revenue
-- Business Purpose: Quantify domestic (UK) vs international market share.
-- -----------------------------------------------------------------------------
SELECT
    i.country,
    COUNT(DISTINCT i.customer_id)                              AS unique_customers,
    COUNT(DISTINCT i.invoice)                                  AS total_orders,
    SUM(oi.quantity)                                           AS units_sold,
    ROUND(SUM(oi.total_amount), 2)                             AS total_revenue,
    ROUND(SUM(oi.total_amount) * 100.0
          / SUM(SUM(oi.total_amount)) OVER (), 2)              AS revenue_share_pct
FROM invoices i
JOIN order_items oi ON i.invoice = oi.invoice
GROUP BY i.country
ORDER BY total_revenue DESC;

-- -----------------------------------------------------------------------------
-- Q6. Average Order Value (AOV) by Country
-- Business Purpose: Spot high-ticket markets for B2B expansion & shipping tiers.
--                   Filters >= 20 orders to avoid distortion from tiny markets.
-- -----------------------------------------------------------------------------
SELECT
    i.country,
    COUNT(DISTINCT i.invoice)                                  AS total_orders,
    COUNT(DISTINCT i.customer_id)                              AS unique_customers,
    ROUND(SUM(oi.total_amount), 2)                             AS total_revenue,
    ROUND(SUM(oi.total_amount) / COUNT(DISTINCT i.invoice), 2) AS avg_order_value
FROM invoices i
JOIN order_items oi ON i.invoice = oi.invoice
GROUP BY i.country
HAVING COUNT(DISTINCT i.invoice) >= 20
ORDER BY avg_order_value DESC;

-- -----------------------------------------------------------------------------
-- Q7. Customer Purchase Frequency Distribution
-- Business Purpose: Understand how often customers reorder within 2 years.
-- -----------------------------------------------------------------------------
WITH cust_orders AS (
    SELECT
        i.customer_id,
        COUNT(DISTINCT i.invoice) AS order_count,
        SUM(oi.total_amount)      AS total_spend
    FROM invoices i
    JOIN order_items oi ON i.invoice = oi.invoice
    GROUP BY i.customer_id
),
bucketed AS (
    SELECT
        CASE
            WHEN order_count = 1             THEN '1 order'
            WHEN order_count = 2             THEN '2 orders'
            WHEN order_count = 3             THEN '3 orders'
            WHEN order_count BETWEEN 4 AND 5 THEN '4-5 orders'
            WHEN order_count BETWEEN 6 AND 10 THEN '6-10 orders'
            WHEN order_count BETWEEN 11 AND 20 THEN '11-20 orders'
            ELSE '21+ orders'
        END AS freq_bucket,
        CASE
            WHEN order_count = 1             THEN 1
            WHEN order_count = 2             THEN 2
            WHEN order_count = 3             THEN 3
            WHEN order_count BETWEEN 4 AND 5 THEN 4
            WHEN order_count BETWEEN 6 AND 10 THEN 5
            WHEN order_count BETWEEN 11 AND 20 THEN 6
            ELSE 7
        END AS sort_order,
        total_spend
    FROM cust_orders
)
SELECT
    freq_bucket,
    COUNT(*)                                           AS customer_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
    ROUND(SUM(total_spend), 2)                         AS total_revenue,
    ROUND(SUM(total_spend) * 100.0
          / SUM(SUM(total_spend)) OVER (), 2)          AS pct_of_revenue
FROM bucketed
GROUP BY freq_bucket, sort_order
ORDER BY sort_order;

-- -----------------------------------------------------------------------------
-- Q8. Customers with No Recent Purchases (Inactive > 90 Days as of Dataset End)
-- Business Purpose: Flag dormant accounts for win-back campaigns prior to RFM.
--                   Uses dataset max date (2011-12-09) as the snapshot date.
-- -----------------------------------------------------------------------------
WITH ref_date AS (
    SELECT DATE(MAX(invoice_date)) AS max_date FROM invoices
),
cust_activity AS (
    SELECT
        i.customer_id,
        MAX(i.invoice_date)       AS last_purchase_date,
        COUNT(DISTINCT i.invoice) AS total_orders,
        SUM(oi.total_amount)      AS lifetime_spend
    FROM invoices i
    JOIN order_items oi ON i.invoice = oi.invoice
    GROUP BY i.customer_id
)
SELECT
    ca.customer_id,
    c.primary_country,
    ca.last_purchase_date,
    DATEDIFF(r.max_date, DATE(ca.last_purchase_date)) AS days_since_last_purchase,
    ca.total_orders,
    ROUND(ca.lifetime_spend, 2)                       AS lifetime_spend
FROM cust_activity ca
CROSS JOIN ref_date r
JOIN customers c ON ca.customer_id = c.customer_id
WHERE DATEDIFF(r.max_date, DATE(ca.last_purchase_date)) > 90
ORDER BY ca.lifetime_spend DESC
LIMIT 50;

-- -----------------------------------------------------------------------------
-- Q9. Top 10% Customer Revenue Contribution
-- Business Purpose: Quantify revenue concentration using deciles (NTILE(10)).
-- -----------------------------------------------------------------------------
WITH customer_rev AS (
    SELECT
        i.customer_id,
        SUM(oi.total_amount) AS total_spend
    FROM invoices i
    JOIN order_items oi ON i.invoice = oi.invoice
    GROUP BY i.customer_id
),
deciles AS (
    SELECT
        customer_id,
        total_spend,
        NTILE(10) OVER (ORDER BY total_spend DESC) AS spend_decile
    FROM customer_rev
)
SELECT
    CASE WHEN spend_decile = 1 THEN 'Top 10% Customers' ELSE 'Bottom 90% Customers' END AS customer_group,
    COUNT(*)                                                                            AS customer_count,
    ROUND(SUM(total_spend), 2)                                                          AS total_revenue,
    ROUND(SUM(total_spend) * 100.0 / SUM(SUM(total_spend)) OVER (), 2)                  AS pct_of_revenue
FROM deciles
GROUP BY customer_group
ORDER BY total_revenue DESC;

-- -----------------------------------------------------------------------------
-- Q10. Products Responsible for 80% of Revenue (Pareto Analysis)
-- Business Purpose: Identify the core SKU catalog driving 80% of sales so
--                   inventory & merchandising focus on highest-impact items.
-- -----------------------------------------------------------------------------
WITH sku_rev AS (
    SELECT
        p.stock_code,
        p.canonical_description,
        p.is_physical_product,
        SUM(oi.total_amount) AS sku_revenue
    FROM products p
    JOIN order_items oi ON p.stock_code = oi.stock_code
    GROUP BY p.stock_code, p.canonical_description, p.is_physical_product
),
pareto AS (
    SELECT
        stock_code,
        canonical_description,
        is_physical_product,
        sku_revenue,
        SUM(sku_revenue) OVER (ORDER BY sku_revenue DESC, stock_code ASC) AS cumulative_rev,
        SUM(sku_revenue) OVER ()                                          AS grand_total_rev
    FROM sku_rev
)
SELECT
    COUNT(*)                                                          AS skus_for_80pct_revenue,
    (SELECT COUNT(*) FROM products)                                   AS total_skus,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM products), 2)      AS pct_of_catalogue,
    ROUND(MAX(cumulative_rev), 2)                                     AS cumulative_revenue,
    ROUND(MAX(cumulative_rev) * 100.0 / MAX(grand_total_rev), 2)      AS cumulative_revenue_pct
FROM pareto
WHERE (cumulative_rev - sku_revenue) / grand_total_rev < 0.80;

-- -----------------------------------------------------------------------------
-- Q11. Month-over-Month (MoM) Revenue Growth
-- Business Purpose: Measure short-term momentum and seasonal swings using LAG().
--                   Remember: 2011-12 only covers Dec 1–9 (partial month).
-- -----------------------------------------------------------------------------
WITH monthly AS (
    SELECT
        DATE_FORMAT(i.invoice_date, '%Y-%m') AS year_month,
        SUM(oi.total_amount)                 AS revenue
    FROM invoices i
    JOIN order_items oi ON i.invoice = oi.invoice
    GROUP BY DATE_FORMAT(i.invoice_date, '%Y-%m')
)
SELECT
    year_month,
    ROUND(revenue, 2)                                                      AS revenue,
    ROUND(LAG(revenue) OVER (ORDER BY year_month), 2)                      AS prev_month_revenue,
    ROUND((revenue - LAG(revenue) OVER (ORDER BY year_month)) * 100.0
          / LAG(revenue) OVER (ORDER BY year_month), 2)                    AS mom_growth_pct
FROM monthly
ORDER BY year_month;

-- -----------------------------------------------------------------------------
-- Q12. Repeat Customer Revenue Contribution
-- Business Purpose: Quantify share of total revenue earned from repeat buyers
--                   vs first-time buyers to justify retention investments.
-- -----------------------------------------------------------------------------
WITH customer_orders AS (
    SELECT
        i.customer_id,
        COUNT(DISTINCT i.invoice) AS order_count,
        SUM(oi.total_amount)      AS total_spend
    FROM invoices i
    JOIN order_items oi ON i.invoice = oi.invoice
    GROUP BY i.customer_id
)
SELECT
    CASE WHEN order_count >= 2 THEN 'Repeat Customers (2+ orders)'
         ELSE 'One-time Customers (1 order)' END                       AS segment,
    COUNT(*)                                                           AS customers,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2)                 AS pct_of_customers,
    ROUND(SUM(total_spend), 2)                                         AS total_revenue,
    ROUND(SUM(total_spend) * 100.0 / SUM(SUM(total_spend)) OVER (), 2) AS pct_of_revenue
FROM customer_orders
GROUP BY segment
ORDER BY total_revenue DESC;
