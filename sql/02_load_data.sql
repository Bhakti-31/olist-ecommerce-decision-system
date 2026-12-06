USE olist_analytics;

-- 1. DIMENSION: Customers
CREATE OR REPLACE VIEW dim_customers AS
SELECT 
    customer_id,
    customer_unique_id,
    customer_city AS city,
    customer_state AS state
FROM customers;

-- 2. DIMENSION: Products
CREATE OR REPLACE VIEW dim_products AS
SELECT 
    p.product_id,
    COALESCE(ct.product_category_name_english, p.product_category_name, 'unknown') AS category_name_english,
    p.product_weight_g
FROM products p
LEFT JOIN category_translation ct 
    ON p.product_category_name = ct.product_category_name;

-- 3. DIMENSION: Sellers
CREATE OR REPLACE VIEW dim_sellers AS
SELECT 
    seller_id,
    seller_city,
    seller_state
FROM sellers;

-- 4. FACT TABLE: Orders (Item-level grain with deduplicated reviews & clean timestamps)
CREATE OR REPLACE VIEW fact_orders AS
WITH dedup_reviews AS (
    SELECT 
        order_id,
        review_score,
        review_comment_message,
        ROW_NUMBER() OVER (
            PARTITION BY order_id 
            ORDER BY review_answer_timestamp DESC, review_creation_date DESC
        ) AS rn
    FROM order_reviews
    WHERE review_score BETWEEN 1 AND 5
)
SELECT 
    o.order_id,
    o.customer_id,
    oi.order_item_id,
    oi.product_id,
    oi.seller_id,
    o.order_status,
    DATE(o.order_purchase_timestamp) AS purchase_date,
    DATE(o.order_estimated_delivery_date) AS estimated_delivery_date,
    DATE(o.order_delivered_customer_date) AS actual_delivery_date,
    DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) AS delivery_delay_days,
    oi.price,
    oi.freight_value,
    r.review_score
FROM orders o
JOIN order_items oi 
    ON o.order_id = oi.order_id
LEFT JOIN dedup_reviews r 
    ON o.order_id = r.order_id AND r.rn = 1
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND o.order_delivered_customer_date >= o.order_purchase_timestamp;
  
  SELECT * FROM fact_orders LIMIT 5;