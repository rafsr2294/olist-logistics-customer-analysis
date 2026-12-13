USE olist_analytics;

-- =====================================================================
-- 1. TREN PENDAPATAN (GMV) & JUMLAH PESANAN BULANAN (MONTH-OVER-MONTH)
-- =====================================================================
WITH monthly_sales AS (
    SELECT
        DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
        COUNT(DISTINCT order_id) AS total_orders,
        ROUND(SUM(total_item_price), 2) AS product_revenue_brl,
        ROUND(SUM(total_freight_value), 2) AS freight_revenue_brl,
        ROUND(SUM(total_order_gmv), 2) AS total_gmv_brl,
        ROUND(AVG(total_order_gmv), 2) AS avg_order_value_brl
    FROM v_order_summary
    WHERE order_status NOT IN ('canceled', 'unavailable')
      AND order_purchase_timestamp IS NOT NULL
    GROUP BY DATE_FORMAT(order_purchase_timestamp, '%Y-%m')
)
SELECT
    order_month,
    total_orders,
    product_revenue_brl,
    freight_revenue_brl,
    total_gmv_brl,
    avg_order_value_brl,
    ROUND(
        100.0 * (total_gmv_brl - LAG(total_gmv_brl) OVER (ORDER BY order_month))
        / NULLIF(LAG(total_gmv_brl) OVER (ORDER BY order_month), 0),
        2
    ) AS mom_gmv_growth_pct
FROM monthly_sales
ORDER BY order_month;

-- =====================================================================
-- 2. TOP 15 KATEGORI PRODUK & KONTRIBUSI KUMULATIF (PARETO ANALYSIS)
-- =====================================================================
WITH category_sales AS (
    SELECT
        COALESCE(t.product_category_name_english, p.product_category_name, 'uncategorized') AS category_english,
        COUNT(DISTINCT oi.order_id) AS total_orders,
        COUNT(*) AS total_items_sold,
        ROUND(SUM(oi.price), 2) AS category_revenue_brl,
        ROUND(AVG(oi.price), 2) AS avg_item_price_brl,
        ROUND(AVG(oi.freight_value), 2) AS avg_item_freight_brl
    FROM order_items oi
    JOIN orders o ON oi.order_id = o.order_id
    LEFT JOIN products p ON oi.product_id = p.product_id
    LEFT JOIN product_category_name_translation t
        ON p.product_category_name = t.product_category_name
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY COALESCE(t.product_category_name_english, p.product_category_name, 'uncategorized')
)
SELECT
    category_english,
    total_orders,
    total_items_sold,
    category_revenue_brl,
    avg_item_price_brl,
    avg_item_freight_brl,
    ROUND(100.0 * category_revenue_brl / SUM(category_revenue_brl) OVER (), 2) AS revenue_share_pct,
    ROUND(
        100.0 * SUM(category_revenue_brl) OVER (ORDER BY category_revenue_brl DESC)
        / SUM(category_revenue_brl) OVER (),
        2
    ) AS cumulative_revenue_pct
FROM category_sales
ORDER BY category_revenue_brl DESC
LIMIT 15;

-- =====================================================================
-- 3. DISTRIBUSI METODE PEMBAYARAN & CICILAN (INSTALLMENTS)
-- =====================================================================
SELECT
    op.payment_type,
    COUNT(DISTINCT op.order_id) AS total_orders,
    COUNT(*) AS payment_transactions,
    ROUND(SUM(op.payment_value), 2) AS total_payment_brl,
    ROUND(100.0 * SUM(op.payment_value) / SUM(SUM(op.payment_value)) OVER (), 2) AS payment_share_pct,
    ROUND(AVG(op.payment_value), 2) AS avg_payment_brl,
    ROUND(AVG(op.payment_installments), 2) AS avg_installments
FROM order_payments op
JOIN orders o ON op.order_id = o.order_id
WHERE o.order_status NOT IN ('canceled', 'unavailable')
  AND op.payment_type <> 'not_defined'
GROUP BY op.payment_type
ORDER BY total_payment_brl DESC;

-- =====================================================================
-- 4. SEGMENTASI PELANGGAN BERBASIS RFM (RECENCY, FREQUENCY, MONETARY)
-- =====================================================================
WITH reference_date AS (
    SELECT MAX(order_purchase_timestamp) AS max_purchase_ts
    FROM v_order_summary
    WHERE order_status = 'delivered'
),
customer_rfm AS (
    SELECT
        v.customer_unique_id,
        DATEDIFF((SELECT max_purchase_ts FROM reference_date), MAX(v.order_purchase_timestamp)) AS recency_days,
        COUNT(DISTINCT v.order_id) AS frequency,
        ROUND(SUM(v.total_order_gmv), 2) AS monetary_brl
    FROM v_order_summary v
    WHERE v.order_status = 'delivered'
      AND v.order_purchase_timestamp IS NOT NULL
    GROUP BY v.customer_unique_id
),
rfm_scores AS (
    SELECT
        customer_unique_id,
        recency_days,
        frequency,
        monetary_brl,
        NTILE(4) OVER (ORDER BY recency_days DESC) AS r_score,
        CASE
            WHEN frequency >= 3 THEN 4
            WHEN frequency = 2 THEN 3
            ELSE 1
        END AS f_score,
        NTILE(4) OVER (ORDER BY monetary_brl ASC) AS m_score
    FROM customer_rfm
),
rfm_segments AS (
    SELECT
        *,
        CASE
            WHEN frequency >= 2 AND r_score >= 3 AND m_score >= 3 THEN 'Champions / Loyal High-Value'
            WHEN frequency >= 2 THEN 'Repeat Customers'
            WHEN r_score = 4 AND m_score >= 3 THEN 'Recent Big Spenders (1x)'
            WHEN r_score >= 3 THEN 'Recent Standard Buyers (1x)'
            ELSE 'At-Risk / Dormant (1x)'
        END AS customer_segment
    FROM rfm_scores
)
SELECT
    customer_segment,
    COUNT(*) AS total_customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS customer_share_pct,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(frequency), 2) AS avg_frequency,
    ROUND(AVG(monetary_brl), 2) AS avg_monetary_brl,
    ROUND(SUM(monetary_brl), 2) AS segment_total_gmv_brl,
    ROUND(100.0 * SUM(monetary_brl) / SUM(SUM(monetary_brl)) OVER (), 2) AS gmv_share_pct
FROM rfm_segments
GROUP BY customer_segment
ORDER BY segment_total_gmv_brl DESC;