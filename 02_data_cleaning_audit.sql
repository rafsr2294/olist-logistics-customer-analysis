USE olist_analytics;

-- =====================================================================
-- 1. AUDIT DISTRIBUSI STATUS PESANAN & KELENGKAPAN TANGGAL PENGIRIMAN
-- =====================================================================
SELECT
    order_status,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN order_delivered_customer_date IS NULL THEN 1 ELSE 0 END) AS null_delivered_date,
    SUM(CASE WHEN order_estimated_delivery_date IS NULL THEN 1 ELSE 0 END) AS null_estimated_date
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;

-- =====================================================================
-- 2. AUDIT PERBEDAAN customer_id VS customer_unique_id
-- =====================================================================
SELECT
    COUNT(*) AS total_customer_rows,
    COUNT(DISTINCT customer_unique_id) AS unique_buyers,
    COUNT(*) - COUNT(DISTINCT customer_unique_id) AS repeat_order_rows
FROM customers;

-- =====================================================================
-- 3. AUDIT GRANULARITAS ITEM, PEMBAYARAN & ULASAN PER order_id
-- =====================================================================
SELECT
    (SELECT COUNT(*) FROM order_items) AS total_item_rows,
    (SELECT COUNT(DISTINCT order_id) FROM order_items) AS orders_with_items,
    (SELECT COUNT(*) FROM order_payments) AS total_payment_rows,
    (SELECT COUNT(DISTINCT order_id) FROM order_payments) AS orders_with_payments,
    (SELECT COUNT(*) FROM order_reviews) AS total_review_rows,
    (SELECT COUNT(DISTINCT order_id) FROM order_reviews) AS orders_with_reviews;

-- =====================================================================
-- 4. BUAT VIEW RINGKASAN PER ORDER (CEGAH DOUBLE COUNTING SAAT JOIN)
-- =====================================================================
CREATE OR REPLACE VIEW v_order_summary AS
WITH items_agg AS (
    SELECT
        order_id,
        COUNT(*) AS item_count,
        COUNT(DISTINCT product_id) AS distinct_products,
        COUNT(DISTINCT seller_id) AS distinct_sellers,
        SUM(price) AS total_item_price,
        SUM(freight_value) AS total_freight_value,
        SUM(price + freight_value) AS total_order_gmv
    FROM order_items
    GROUP BY order_id
),
payments_agg AS (
    SELECT
        order_id,
        COUNT(*) AS payment_rows,
        MAX(payment_installments) AS max_installments,
        SUM(payment_value) AS total_payment_value
    FROM order_payments
    GROUP BY order_id
),
reviews_agg AS (
    SELECT
        order_id,
        AVG(review_score) AS avg_review_score,
        MAX(review_score) AS max_review_score
    FROM order_reviews
    GROUP BY order_id
)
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
    COALESCE(ia.item_count, 0) AS item_count,
    COALESCE(ia.distinct_products, 0) AS distinct_products,
    COALESCE(ia.distinct_sellers, 0) AS distinct_sellers,
    COALESCE(ia.total_item_price, 0.00) AS total_item_price,
    COALESCE(ia.total_freight_value, 0.00) AS total_freight_value,
    COALESCE(ia.total_order_gmv, 0.00) AS total_order_gmv,
    COALESCE(pa.payment_rows, 0) AS payment_rows,
    COALESCE(pa.max_installments, 0) AS max_installments,
    COALESCE(pa.total_payment_value, 0.00) AS total_payment_value,
    ra.avg_review_score
FROM orders o
LEFT JOIN customers c
    ON o.customer_id = c.customer_id
LEFT JOIN items_agg ia
    ON o.order_id = ia.order_id
LEFT JOIN payments_agg pa
    ON o.order_id = pa.order_id
LEFT JOIN reviews_agg ra
    ON o.order_id = ra.order_id;