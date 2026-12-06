USE olist_analytics;

-- AUDIT 5: Check Invalid Timestamps (Delivered before Purchased or Missing Delivery Dates)
SELECT 
    COUNT(*) AS total_delivered_orders,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS missing_delivery_date,
    SUM(CASE WHEN order_delivered_customer_date < order_purchase_timestamp THEN 1 ELSE 0 END) AS delivered_before_purchase
FROM orders
WHERE order_status = 'delivered';