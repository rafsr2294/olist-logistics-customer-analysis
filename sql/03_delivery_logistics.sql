USE olist_analytics;

-- =====================================================================
-- 1. RINGKASAN PERFORMA PENGIRIMAN SECARA KESELURUHAN (DELIVERED ORDERS)
-- =====================================================================
WITH delivery_metrics AS (
    SELECT
        order_id,
        customer_state,
        total_order_gmv,
        total_freight_value,
        avg_review_score,
        TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_approved_at) / 24.0 AS approval_days,
        TIMESTAMPDIFF(HOUR, order_approved_at, order_delivered_carrier_date) / 24.0 AS seller_handling_days,
        TIMESTAMPDIFF(HOUR, order_delivered_carrier_date, order_delivered_customer_date) / 24.0 AS carrier_transit_days,
        TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_delivered_customer_date) / 24.0 AS total_delivery_days,
        TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) AS delay_vs_estimate_days
    FROM v_order_summary
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
      AND order_estimated_delivery_date IS NOT NULL
)
SELECT
    COUNT(*) AS valid_delivered_orders,
    ROUND(AVG(approval_days), 2) AS avg_approval_days,
    ROUND(AVG(seller_handling_days), 2) AS avg_seller_handling_days,
    ROUND(AVG(carrier_transit_days), 2) AS avg_carrier_transit_days,
    ROUND(AVG(total_delivery_days), 2) AS avg_total_delivery_days,
    SUM(CASE WHEN delay_vs_estimate_days > 0 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(100.0 * SUM(CASE WHEN delay_vs_estimate_days > 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_delivery_rate_pct
FROM delivery_metrics;

-- =====================================================================
-- 2. DAMPAK KETERLAMBATAN PENGIRIMAN TERHADAP REVIEW SCORE PELANGGAN
-- =====================================================================
WITH delivery_delay_bucket AS (
    SELECT
        order_id,
        avg_review_score,
        TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) AS delay_days,
        CASE
            WHEN TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) <= -3
                THEN '1. Early (> 3 days ahead)'
            WHEN TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) BETWEEN -2 AND 0
                THEN '2. On-Time (0-2 days ahead)'
            WHEN TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) BETWEEN 1 AND 3
                THEN '3. Slightly Late (1-3 days)'
            WHEN TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) BETWEEN 4 AND 7
                THEN '4. Moderately Late (4-7 days)'
            ELSE '5. Severely Late (> 7 days)'
        END AS delivery_timeliness
    FROM v_order_summary
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
      AND avg_review_score IS NOT NULL
)
SELECT
    delivery_timeliness,
    COUNT(*) AS total_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS order_share_pct,
    ROUND(AVG(avg_review_score), 2) AS avg_review_score,
    ROUND(100.0 * SUM(CASE WHEN avg_review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*), 2) AS low_rating_1_2_pct
FROM delivery_delay_bucket
GROUP BY delivery_timeliness
ORDER BY delivery_timeliness;

-- =====================================================================
-- 3. PERFORMA PENGIRIMAN & ONGKOS KIRIM BERDASARKAN STATE TUJUAN (CUSTOMER)
-- =====================================================================
SELECT
    customer_state,
    COUNT(*) AS delivered_orders,
    ROUND(AVG(TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_delivered_customer_date) / 24.0), 2) AS avg_delivery_days,
    ROUND(100.0 * SUM(CASE WHEN TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) > 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS late_rate_pct,
    ROUND(AVG(total_freight_value), 2) AS avg_freight_brl,
    ROUND(100.0 * SUM(total_freight_value) / NULLIF(SUM(total_item_price), 0), 2) AS freight_to_price_ratio_pct,
    ROUND(AVG(avg_review_score), 2) AS avg_review_score
FROM v_order_summary
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
GROUP BY customer_state
HAVING COUNT(*) >= 100
ORDER BY late_rate_pct DESC;

-- =====================================================================
-- 4. TOP 15 RUTE ANTAR-STATE (SELLER -> CUSTOMER) DENGAN TINGKAT KETERLAMBATAN TERTINGGI
-- =====================================================================
WITH route_orders AS (
    SELECT DISTINCT
        o.order_id,
        s.seller_state,
        c.customer_state,
        CONCAT(s.seller_state, ' -> ', c.customer_state) AS route,
        TIMESTAMPDIFF(HOUR, o.order_purchase_timestamp, o.order_delivered_customer_date) / 24.0 AS delivery_days,
        CASE
            WHEN TIMESTAMPDIFF(DAY, o.order_estimated_delivery_date, o.order_delivered_customer_date) > 0 THEN 1
            ELSE 0
        END AS is_late,
        oi.freight_value
    FROM orders o
    JOIN customers c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN sellers s ON oi.seller_id = s.seller_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT
    route,
    seller_state,
    customer_state,
    COUNT(*) AS total_route_shipments,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    ROUND(100.0 * SUM(is_late) / COUNT(*), 2) AS late_rate_pct,
    ROUND(AVG(freight_value), 2) AS avg_item_freight_brl
FROM route_orders
GROUP BY route, seller_state, customer_state
HAVING COUNT(*) >= 150
ORDER BY late_rate_pct DESC, total_route_shipments DESC
LIMIT 15;