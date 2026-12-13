USE olist_analytics;

-- =====================================================================
-- 1. MONTHLY CUSTOMER ACQUISITION COHORT RETENTION (MONTH 0 - MONTH 6)
-- =====================================================================
WITH customer_first_order AS (
    SELECT
        customer_unique_id,
        DATE_FORMAT(MIN(order_purchase_timestamp), '%Y-%m-01') AS cohort_date
    FROM v_order_summary
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp IS NOT NULL
    GROUP BY customer_unique_id
),
customer_monthly_activity AS (
    SELECT DISTINCT
        v.customer_unique_id,
        cfo.cohort_date,
        DATE_FORMAT(v.order_purchase_timestamp, '%Y-%m-01') AS activity_date,
        TIMESTAMPDIFF(
            MONTH,
            cfo.cohort_date,
            DATE_FORMAT(v.order_purchase_timestamp, '%Y-%m-01')
        ) AS month_index
    FROM v_order_summary v
    JOIN customer_first_order cfo
        ON v.customer_unique_id = cfo.customer_unique_id
    WHERE v.order_status = 'delivered'
      AND v.order_purchase_timestamp IS NOT NULL
      AND cfo.cohort_date BETWEEN '2017-01-01' AND '2018-02-01'
),
cohort_counts AS (
    SELECT
        DATE_FORMAT(cohort_date, '%Y-%m') AS cohort_month,
        month_index,
        COUNT(DISTINCT customer_unique_id) AS active_customers
    FROM customer_monthly_activity
    WHERE month_index BETWEEN 0 AND 6
    GROUP BY DATE_FORMAT(cohort_date, '%Y-%m'), month_index
)
SELECT
    cohort_month,
    MAX(CASE WHEN month_index = 0 THEN active_customers END) AS cohort_size_m0,
    ROUND(100.0 * MAX(CASE WHEN month_index = 1 THEN active_customers ELSE 0 END)
        / NULLIF(MAX(CASE WHEN month_index = 0 THEN active_customers END), 0), 2) AS m1_retention_pct,
    ROUND(100.0 * MAX(CASE WHEN month_index = 2 THEN active_customers ELSE 0 END)
        / NULLIF(MAX(CASE WHEN month_index = 0 THEN active_customers END), 0), 2) AS m2_retention_pct,
    ROUND(100.0 * MAX(CASE WHEN month_index = 3 THEN active_customers ELSE 0 END)
        / NULLIF(MAX(CASE WHEN month_index = 0 THEN active_customers END), 0), 2) AS m3_retention_pct,
    ROUND(100.0 * MAX(CASE WHEN month_index = 4 THEN active_customers ELSE 0 END)
        / NULLIF(MAX(CASE WHEN month_index = 0 THEN active_customers END), 0), 2) AS m4_retention_pct,
    ROUND(100.0 * MAX(CASE WHEN month_index = 5 THEN active_customers ELSE 0 END)
        / NULLIF(MAX(CASE WHEN month_index = 0 THEN active_customers END), 0), 2) AS m5_retention_pct,
    ROUND(100.0 * MAX(CASE WHEN month_index = 6 THEN active_customers ELSE 0 END)
        / NULLIF(MAX(CASE WHEN month_index = 0 THEN active_customers END), 0), 2) AS m6_retention_pct
FROM cohort_counts
GROUP BY cohort_month
ORDER BY cohort_month;

-- =====================================================================
-- 2. EXECUTIVE KPI SCORECARD (RINGKASAN METRIK UTAMA KESELURUHAN)
-- =====================================================================
SELECT
    COUNT(DISTINCT order_id) AS total_valid_orders,
    COUNT(DISTINCT customer_unique_id) AS total_unique_buyers,
    ROUND(SUM(total_item_price), 2) AS total_product_revenue_brl,
    ROUND(SUM(total_freight_value), 2) AS total_freight_revenue_brl,
    ROUND(SUM(total_order_gmv), 2) AS total_gmv_brl,
    ROUND(AVG(total_order_gmv), 2) AS overall_aov_brl,
    ROUND(AVG(avg_review_score), 2) AS overall_avg_review_score,
    ROUND(AVG(
        CASE
            WHEN order_status = 'delivered' AND order_delivered_customer_date IS NOT NULL
            THEN TIMESTAMPDIFF(HOUR, order_purchase_timestamp, order_delivered_customer_date) / 24.0
        END
    ), 2) AS avg_delivery_days,
    ROUND(100.0 * SUM(
        CASE
            WHEN order_status = 'delivered'
             AND order_delivered_customer_date IS NOT NULL
             AND TIMESTAMPDIFF(DAY, order_estimated_delivery_date, order_delivered_customer_date) > 0
            THEN 1 ELSE 0
        END
    ) / NULLIF(SUM(
        CASE
            WHEN order_status = 'delivered' AND order_delivered_customer_date IS NOT NULL
            THEN 1 ELSE 0
        END
    ), 0), 2) AS overall_late_delivery_pct
FROM v_order_summary
WHERE order_status NOT IN ('canceled', 'unavailable');

-- =====================================================================
-- 3. VIEW REPORTING SIAP VISUALISASI (BI / PYTHON / EXCEL)
-- =====================================================================
CREATE OR REPLACE VIEW v_bi_order_fact AS
SELECT
    v.order_id,
    v.customer_unique_id,
    v.customer_city,
    v.customer_state,
    v.order_status,
    DATE(v.order_purchase_timestamp) AS order_date,
    DATE_FORMAT(v.order_purchase_timestamp, '%Y-%m') AS order_month,
    DAYNAME(v.order_purchase_timestamp) AS order_day_of_week,
    HOUR(v.order_purchase_timestamp) AS order_hour,
    v.item_count,
    v.total_item_price,
    v.total_freight_value,
    v.total_order_gmv,
    v.max_installments,
    v.avg_review_score,
    CASE
        WHEN v.order_status = 'delivered' AND v.order_delivered_customer_date IS NOT NULL
        THEN ROUND(TIMESTAMPDIFF(HOUR, v.order_purchase_timestamp, v.order_delivered_customer_date) / 24.0, 2)
        ELSE NULL
    END AS actual_delivery_days,
    CASE
        WHEN v.order_status = 'delivered' AND v.order_delivered_customer_date IS NOT NULL
        THEN TIMESTAMPDIFF(DAY, v.order_estimated_delivery_date, v.order_delivered_customer_date)
        ELSE NULL
    END AS delay_vs_estimate_days,
    CASE
        WHEN v.order_status = 'delivered' AND v.order_delivered_customer_date IS NOT NULL THEN
            CASE
                WHEN TIMESTAMPDIFF(DAY, v.order_estimated_delivery_date, v.order_delivered_customer_date) <= 0
                    THEN 'On-Time / Early'
                ELSE 'Late'
            END
        ELSE 'Not Delivered'
    END AS delivery_sla_status
FROM v_order_summary v
WHERE v.order_status NOT IN ('canceled', 'unavailable')
  AND v.order_purchase_timestamp IS NOT NULL;