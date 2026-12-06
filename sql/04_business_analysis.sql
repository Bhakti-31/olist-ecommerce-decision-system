USE olist_analytics;

-- =====================================================================
-- QUESTION 1: Revenue & Order Growth Trend (Month-over-Month Growth %)
-- Uses: CTE + Window Function (LAG) to track business momentum
-- =====================================================================
WITH monthly_revenue AS (
    SELECT 
        DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(oi.price + oi.freight_value), 2) AS total_gmv
    FROM vw_clean_orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m')
)
SELECT 
    order_month,
    total_orders,
    total_gmv,
    LAG(total_gmv) OVER (ORDER BY order_month) AS prev_month_gmv,
    ROUND(
        (total_gmv - LAG(total_gmv) OVER (ORDER BY order_month)) * 100.0 / 
        NULLIF(LAG(total_gmv) OVER (ORDER BY order_month), 0), 
    2) AS mom_growth_pct
FROM monthly_revenue
ORDER BY order_month;


-- =====================================================================
-- QUESTION 2: Logistics Bottleneck — Does Late Delivery Kill Ratings?
-- Uses: Multi-table JOIN + CASE grouping to connect operations to CX
-- =====================================================================
SELECT 
    o.delivery_status,
    CASE 
        WHEN o.delivery_delay_days <= 0 THEN '0. On-Time or Early'
        WHEN o.delivery_delay_days BETWEEN 1 AND 3 THEN '1. 1-3 Days Late'
        WHEN o.delivery_delay_days BETWEEN 4 AND 7 THEN '2. 4-7 Days Late'
        ELSE '3. > 7 Days Late'
    END AS delay_bucket,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(AVG(r.review_score), 2) AS avg_review_score,
    ROUND(SUM(CASE WHEN r.review_score = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS one_star_pct
FROM vw_clean_orders o
JOIN vw_clean_reviews r ON o.order_id = r.order_id
GROUP BY o.delivery_status, delay_bucket
ORDER BY delay_bucket;


-- =====================================================================
-- QUESTION 3: Top 10 Revenue-Generating Categories & Their Return/Rating Health
-- Uses: 3-table JOIN + Window Function (DENSE_RANK)
-- =====================================================================
WITH category_perf AS (
    SELECT 
        p.category_english,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(oi.price), 2) AS product_revenue,
        ROUND(AVG(r.review_score), 2) AS avg_rating
    FROM vw_clean_orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN vw_clean_products p ON oi.product_id = p.product_id
    LEFT JOIN vw_clean_reviews r ON o.order_id = r.order_id
    GROUP BY p.category_english
)
SELECT 
    DENSE_RANK() OVER (ORDER BY product_revenue DESC) AS revenue_rank,
    category_english,
    total_orders,
    product_revenue,
    avg_rating
FROM category_perf
LIMIT 10;

 

-- =====================================================================
-- QUESTION 4: Which States Have the Worst Delivery Delays?
-- Concept Revised: CASE WHEN inside SUM() + HAVING to filter grouped results
-- =====================================================================
SELECT 
    customer_state,
    COUNT(order_id) AS total_orders,
    SUM(CASE WHEN delivery_status = 'Late' THEN 1 ELSE 0 END) AS late_orders,
    ROUND(SUM(CASE WHEN delivery_status = 'Late' THEN 1 ELSE 0 END) * 100.0 / COUNT(order_id), 2) AS late_pct,
    ROUND(AVG(actual_delivery_days), 1) AS avg_delivery_days
FROM vw_clean_orders
GROUP BY customer_state
HAVING COUNT(order_id) >= 500
ORDER BY late_pct DESC;


-- =====================================================================
-- QUESTION 5: True Customer Repeat Rate (1-Time vs. Repeat Buyers)
-- Concept Revised: CTE (WITH clause) to do a two-step aggregation
-- =====================================================================
WITH customer_orders AS (
    -- Step 1: Count how many orders each unique human placed
    SELECT 
        customer_unique_id,
        COUNT(DISTINCT order_id) AS order_count
    FROM vw_clean_orders
    GROUP BY customer_unique_id
)
-- Step 2: Bucket those humans into One-Time vs. Repeat Buyers
SELECT 
    CASE 
        WHEN order_count = 1 THEN 'One-Time Buyer'
        ELSE 'Repeat Buyer'
    END AS customer_type,
    COUNT(customer_unique_id) AS total_customers,
    ROUND(COUNT(customer_unique_id) * 100.0 / SUM(COUNT(customer_unique_id)) OVER(), 2) AS pct_share
FROM customer_orders
GROUP BY customer_type;

 

-- =====================================================================
-- QUESTION 6: Payment Behavior — Do EMI Installments Drive Bigger Orders?
-- Uses: Multi-table JOIN + Payment Type & Installment Bucketing
-- =====================================================================
SELECT 
    op.payment_type,
    CASE 
        WHEN op.payment_installments = 1 THEN '1. Full Payment (1x)'
        WHEN op.payment_installments BETWEEN 2 AND 5 THEN '2. Short EMI (2-5x)'
        ELSE '3. Long EMI (6x+)'
    END AS installment_bucket,
    COUNT(DISTINCT o.order_id) AS total_orders,
    ROUND(AVG(op.payment_value), 2) AS avg_order_value,
    ROUND(SUM(op.payment_value), 2) AS total_payment_volume
FROM vw_clean_orders o
JOIN order_payments op ON o.order_id = op.order_id
GROUP BY op.payment_type, installment_bucket
ORDER BY total_payment_volume DESC;


-- =====================================================================
-- QUESTION 7: Seller Accountability — Top 10 Worst Sellers Causing Delays
-- Uses: 3-table JOIN + HAVING filter + Window Function (RANK)
-- =====================================================================
SELECT 
    RANK() OVER (ORDER BY SUM(CASE WHEN o.delivery_status = 'Late' THEN 1 ELSE 0 END) * 1.0 / COUNT(DISTINCT o.order_id) DESC) AS delay_rank,
    oi.seller_id,
    s.seller_city,
    s.seller_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    SUM(CASE WHEN o.delivery_status = 'Late' THEN 1 ELSE 0 END) AS late_orders,
    ROUND(SUM(CASE WHEN o.delivery_status = 'Late' THEN 1 ELSE 0 END) * 100.0 / COUNT(DISTINCT o.order_id), 2) AS seller_late_pct,
    ROUND(AVG(r.review_score), 2) AS avg_seller_rating
FROM vw_clean_orders o
JOIN order_items oi ON o.order_id = oi.order_id
JOIN sellers s ON oi.seller_id = s.seller_id
LEFT JOIN vw_clean_reviews r ON o.order_id = r.order_id
GROUP BY oi.seller_id, s.seller_city, s.seller_state
HAVING COUNT(DISTINCT o.order_id) >= 50
ORDER BY seller_late_pct DESC
LIMIT 10;

 
-- =====================================================================
-- QUESTION 8: Freight Cost Burden — Which Categories Have Highest Shipping-to-Price Ratio?
-- Business Value: Identifies bulky/heavy categories where high delivery fees hurt conversion
-- =====================================================================
SELECT 
    p.category_english,
    COUNT(oi.order_id) AS total_items_sold,
    ROUND(AVG(oi.price), 2) AS avg_item_price,
    ROUND(AVG(oi.freight_value), 2) AS avg_freight_cost,
    ROUND(AVG(oi.freight_value) * 100.0 / NULLIF(AVG(oi.price), 0), 2) AS freight_to_price_pct
FROM order_items oi
JOIN vw_clean_products p ON oi.product_id = p.product_id
JOIN vw_clean_orders o ON oi.order_id = o.order_id
GROUP BY p.category_english
HAVING COUNT(oi.order_id) >= 200
ORDER BY freight_to_price_pct DESC
LIMIT 10;


-- =====================================================================
-- QUESTION 9: Geographic Revenue Concentration (Cumulative % / Pareto Analysis)
-- Uses: Window Function (SUM() OVER) to find which states drive 80% of GMV
-- =====================================================================
WITH state_revenue AS (
    SELECT 
        o.customer_state,
        COUNT(DISTINCT o.order_id) AS total_orders,
        ROUND(SUM(oi.price + oi.freight_value), 2) AS state_gmv
    FROM vw_clean_orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY o.customer_state
)
SELECT 
    customer_state,
    total_orders,
    state_gmv,
    ROUND(state_gmv * 100.0 / SUM(state_gmv) OVER(), 2) AS revenue_share_pct,
    ROUND(SUM(state_gmv) OVER(ORDER BY state_gmv DESC) * 100.0 / SUM(state_gmv) OVER(), 2) AS cumulative_revenue_pct
FROM state_revenue
ORDER BY state_gmv DESC
LIMIT 10;


-- =====================================================================
-- QUESTION 10: Peak Shopping Behavior — When Do Customers Buy Most?
-- Business Value: Helps marketing teams schedule flash sales and ad spend
-- =====================================================================
SELECT 
    DAYNAME(order_purchase_timestamp) AS day_of_week,
    CASE 
        WHEN HOUR(order_purchase_timestamp) BETWEEN 6 AND 11 THEN '1. Morning (6 AM - 12 PM)'
        WHEN HOUR(order_purchase_timestamp) BETWEEN 12 AND 17 THEN '2. Afternoon (12 PM - 6 PM)'
        WHEN HOUR(order_purchase_timestamp) BETWEEN 18 AND 23 THEN '3. Evening (6 PM - 12 AM)'
        ELSE '4. Late Night (12 AM - 6 AM)'
    END AS time_of_day,
    COUNT(order_id) AS total_orders,
    ROUND(COUNT(order_id) * 100.0 / SUM(COUNT(order_id)) OVER(), 2) AS order_share_pct
FROM vw_clean_orders
GROUP BY day_of_week, time_of_day
ORDER BY total_orders DESC
LIMIT 10;