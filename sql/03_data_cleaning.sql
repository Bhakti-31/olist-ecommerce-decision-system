USE olist_analytics;

-- AUDIT 1: Check Order Status Distribution (Are there canceled or undelivered orders?)
SELECT 
    order_status, 
    COUNT(*) AS total_orders,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_share
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;

-- AUDIT 2: Check Missing / Unmapped Product Categories
SELECT 
    COUNT(*) AS total_products,
    SUM(CASE WHEN p.product_category_name IS NULL THEN 1 ELSE 0 END) AS missing_portuguese_cat,
    SUM(CASE WHEN p.product_category_name IS NOT NULL AND ct.product_category_name_english IS NULL THEN 1 ELSE 0 END) AS missing_english_translation
FROM products p
LEFT JOIN category_translation ct 
    ON p.product_category_name = ct.product_category_name;

-- AUDIT 3: Check Duplicate Review IDs & Corrupted Dates in order_reviews
SELECT 
    COUNT(*) AS total_review_rows,
    COUNT(DISTINCT review_id) AS unique_review_ids,
    COUNT(*) - COUNT(DISTINCT review_id) AS duplicate_review_rows,
    SUM(CASE WHEN review_score NOT BETWEEN 1 AND 5 OR review_score IS NULL THEN 1 ELSE 0 END) AS invalid_scores
FROM order_reviews;

-- AUDIT 4: Check True Repeat Customers (customer_id vs customer_unique_id trap)
SELECT 
    COUNT(DISTINCT customer_id) AS distinct_order_customer_ids,
    COUNT(DISTINCT customer_unique_id) AS actual_unique_humans
FROM customers;

-- ==========================================
-- PART 2: CREATE CLEAN ANALYTICAL VIEWS
-- ==========================================

-- View 1: Clean Products (Translates to English & standardizes NULLs to 'Unknown')
CREATE OR REPLACE VIEW vw_clean_products AS
SELECT 
    p.product_id,
    COALESCE(
        ct.product_category_name_english,
        CASE 
            WHEN p.product_category_name = 'pc_gamer' THEN 'pc_gamer'
            WHEN p.product_category_name = 'portateis_cozinha_e_preparadores_de_alimentos' THEN 'kitchen_appliances'
            ELSE 'unknown'
        END
    ) AS category_english,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm
FROM products p
LEFT JOIN category_translation ct 
    ON p.product_category_name = ct.product_category_name;

-- View 2: Clean Reviews (Removes the 789 duplicates using ROW_NUMBER & filters invalid scores)
CREATE OR REPLACE VIEW vw_clean_reviews AS
WITH ranked_reviews AS (
    SELECT 
        review_id,
        order_id,
        review_score,
        review_comment_title,
        review_comment_message,
        review_creation_date,
        ROW_NUMBER() OVER (PARTITION BY review_id ORDER BY review_creation_date DESC) AS rn
    FROM order_reviews
    WHERE review_score BETWEEN 1 AND 5
)
SELECT 
    review_id,
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date
FROM ranked_reviews
WHERE rn = 1;

-- View 3: Clean Delivered Orders (Adds delivery delay metrics for operational analysis)
CREATE OR REPLACE VIEW vw_clean_orders AS
SELECT 
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    c.customer_city,
    c.customer_state,
    o.order_status,
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    DATEDIFF(o.order_delivered_customer_date, o.order_purchase_timestamp) AS actual_delivery_days,
    DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) AS delivery_delay_days,
    CASE 
        WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 'Late'
        ELSE 'On-Time'
    END AS delivery_status
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;