USE olist_analytics;

-- =====================================================================
-- 1. TOP 15 SELLER BERDASARKAN GMV & PERFORMA PENGIRIMANNYA
-- =====================================================================
WITH seller_perf AS (
    SELECT
        oi.seller_id,
        s.seller_city,
        s.seller_state,
        COUNT(DISTINCT oi.order_id) AS total_orders,
        COUNT(*) AS total_items_sold,
        ROUND(SUM(oi.price + oi.freight_value), 2) AS total_gmv_brl,
        ROUND(AVG(
            TIMESTAMPDIFF(HOUR, o.order_purchase_timestamp, o.order_delivered_customer_date) / 24.0
        ), 2) AS avg_delivery_days,
        ROUND(100.0 * SUM(
            CASE
                WHEN TIMESTAMPDIFF(DAY, o.order_estimated_delivery_date, o.order_delivered_customer_date) > 0 THEN 1
                ELSE 0
            END
        ) / NULLIF(COUNT(*), 0), 2) AS late_item_rate_pct
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    LEFT JOIN sellers s ON oi.seller_id = s.seller_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY oi.seller_id, s.seller_city, s.seller_state
)
SELECT
    seller_id,
    seller_city,
    seller_state,
    total_orders,
    total_items_sold,
    total_gmv_brl,
    ROUND(100.0 * total_gmv_brl / SUM(total_gmv_brl) OVER (), 2) AS gmv_share_all_sellers_pct,
    avg_delivery_days,
    late_item_rate_pct
FROM seller_perf
ORDER BY total_gmv_brl DESC
LIMIT 15;

-- =====================================================================
-- 2. KONSENTRASI GMV ANTAR-SELLER (SEBERAPA TERPUSAT PENJUALAN DI OLIST?)
-- =====================================================================
WITH seller_totals AS (
    SELECT
        oi.seller_id,
        SUM(oi.price + oi.freight_value) AS seller_gmv
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY oi.seller_id
),
ranked_sellers AS (
    SELECT
        seller_id,
        seller_gmv,
        ROW_NUMBER() OVER (ORDER BY seller_gmv DESC) AS rn,
        COUNT(*) OVER () AS total_sellers,
        SUM(seller_gmv) OVER () AS grand_total_gmv,
        SUM(seller_gmv) OVER (ORDER BY seller_gmv DESC) AS running_gmv
    FROM seller_totals
)
SELECT
    CASE
        WHEN rn <= 10 THEN 'Top 10 Sellers'
        WHEN rn <= 50 THEN 'Top 11-50 Sellers'
        WHEN rn <= 200 THEN 'Top 51-200 Sellers'
        ELSE 'Remaining Sellers (>200)'
    END AS seller_tier,
    COUNT(*) AS seller_count,
    ROUND(100.0 * COUNT(*) / MAX(total_sellers), 2) AS seller_pct,
    ROUND(SUM(seller_gmv), 2) AS tier_gmv_brl,
    ROUND(100.0 * SUM(seller_gmv) / MAX(grand_total_gmv), 2) AS tier_gmv_share_pct
FROM ranked_sellers
GROUP BY
    CASE
        WHEN rn <= 10 THEN 'Top 10 Sellers'
        WHEN rn <= 50 THEN 'Top 11-50 Sellers'
        WHEN rn <= 200 THEN 'Top 51-200 Sellers'
        ELSE 'Remaining Sellers (>200)'
    END
ORDER BY tier_gmv_brl DESC;

-- =====================================================================
-- 3. PENGARUH BERAT PRODUK (WEIGHT) TERHADAP ONGKOS KIRIM (FREIGHT)
-- =====================================================================
WITH item_weight_bucket AS (
    SELECT
        oi.freight_value,
        p.product_weight_g,
        CASE
            WHEN p.product_weight_g IS NULL OR p.product_weight_g <= 0 THEN 'Unknown / 0g'
            WHEN p.product_weight_g <= 500 THEN '1. Light (<= 500g)'
            WHEN p.product_weight_g <= 2000 THEN '2. Medium (501g - 2kg)'
            WHEN p.product_weight_g <= 10000 THEN '3. Heavy (2kg - 10kg)'
            ELSE '4. Extra Heavy (> 10kg)'
        END AS weight_tier
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    LEFT JOIN products p ON oi.product_id = p.product_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    weight_tier,
    COUNT(*) AS total_items,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS item_share_pct,
    ROUND(AVG(product_weight_g), 1) AS avg_weight_g,
    ROUND(AVG(freight_value), 2) AS avg_freight_brl,
    ROUND(SUM(freight_value), 2) AS total_freight_brl
FROM item_weight_bucket
GROUP BY weight_tier
ORDER BY weight_tier;

-- =====================================================================
-- 4. RINGKASAN KOTA TUJUAN TERBESAR (TOP 15 CUSTOMER CITIES)
-- =====================================================================
SELECT
    customer_city,
    customer_state,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(SUM(total_order_gmv), 2) AS total_gmv_brl,
    ROUND(AVG(total_order_gmv), 2) AS avg_order_value_brl,
    ROUND(AVG(
        CASE
            WHEN order_status = 'delivered' AND order_delivered_customer_date IS NOT NULL
            THEN TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_delivered_customer_date) / 24.0
        END
    ), 2) AS avg_delivery_days,
    ROUND(AVG(avg_review_score), 2) AS avg_review_score
FROM v_order_summary
WHERE order_status NOT IN ('canceled', 'unavailable')
  AND customer_city IS NOT NULL
GROUP BY customer_city, customer_state
ORDER BY total_gmv_brl DESC
LIMIT 15;