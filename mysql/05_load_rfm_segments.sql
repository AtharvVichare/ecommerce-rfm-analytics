-- =============================================================================
-- 05_load_rfm_segments.sql
-- Purpose: Load RFM scores & K-Means clusters into `ecommerce_analytics`
--          so Power BI Desktop can join segments directly to transactions.
-- =============================================================================

USE ecommerce_analytics;

DROP TABLE IF EXISTS customer_segments;

CREATE TABLE customer_segments (
    customer_id     INT            NOT NULL,
    primary_country VARCHAR(100)   NOT NULL,
    first_purchase  DATETIME       NOT NULL,
    last_purchase   DATETIME       NOT NULL,
    recency         INT            NOT NULL,
    frequency       INT            NOT NULL,
    monetary        DECIMAL(12,4)  NOT NULL,
    total_units     INT            NOT NULL,
    avg_order_value DECIMAL(12,4)  NOT NULL,
    r_score         TINYINT        NOT NULL,
    f_score         TINYINT        NOT NULL,
    m_score         TINYINT        NOT NULL,
    rfm_code        CHAR(3)        NOT NULL,
    rfm_score_sum   TINYINT        NOT NULL,
    rfm_segment     VARCHAR(40)    NOT NULL,
    cluster_id      TINYINT        NOT NULL,
    cluster_label   VARCHAR(40)    NOT NULL,
    PRIMARY KEY (customer_id),
    INDEX idx_seg_rfm (rfm_segment),
    INDEX idx_seg_cluster (cluster_label),
    CONSTRAINT fk_segments_customer
        FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

LOAD DATA LOCAL INFILE 'D:/RFM/rfm_outputs/rfm_customer_segments.csv'
INTO TABLE customer_segments
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
    customer_id,
    primary_country,
    @first_purchase_str,
    @last_purchase_str,
    recency,
    frequency,
    monetary,
    total_units,
    avg_order_value,
    r_score,
    f_score,
    m_score,
    rfm_code,
    rfm_score_sum,
    rfm_segment,
    cluster_id,
    cluster_label
)
SET
    first_purchase = STR_TO_DATE(@first_purchase_str, '%Y-%m-%d %H:%i:%s'),
    last_purchase  = STR_TO_DATE(@last_purchase_str,  '%Y-%m-%d %H:%i:%s');

ANALYZE TABLE customer_segments;

-- Quick validation: should return 5,878 rows and £17,374,804.27
SELECT
    COUNT(*)                    AS segmented_customers,
    ROUND(SUM(monetary), 2)     AS total_revenue,
    COUNT(DISTINCT rfm_segment) AS rfm_segments,
    COUNT(DISTINCT cluster_id)  AS kmeans_clusters
FROM customer_segments;
