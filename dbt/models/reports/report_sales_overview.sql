-- models/reports/report_sales_overview.sql
WITH daily_sales AS (
    SELECT
        DATE(o.order_date) AS sale_date,
        COUNT(DISTINCT o.order_id) AS order_count,
        COUNT(DISTINCT o.customer_id) AS customer_count,
        SUM(o.order_amount) AS total_revenue,
        SUM(oi.quantity) AS total_items_sold,
        COUNT(DISTINCT oi.product_id) AS unique_products_sold
    FROM {{ ref('stg_orders') }} o
    JOIN {{ ref('stg_order_items') }} oi
        ON o.order_id = oi.order_id
    WHERE o.order_status = 'PAID'
        AND o.order_date >= DATEADD(month, -12, CURRENT_DATE())
    GROUP BY 1
),

cancellations AS (
    SELECT
        DATE(order_date) AS cancel_date,
        COUNT(*) AS cancel_count,
        SUM(order_amount) AS canceled_amount
    FROM {{ ref('stg_orders') }}
    WHERE order_status = 'CANCELLED'
        AND order_date >= DATEADD(month, -12, CURRENT_DATE())
    GROUP BY 1
),

customer_metrics AS (
    SELECT
        DATE(order_date) AS metric_date,
        AVG(order_amount) AS avg_order_value,
        COUNT(DISTINCT customer_id) / NULLIF(COUNT(DISTINCT order_id), 0) AS repeat_customer_rate
    FROM {{ ref('stg_orders') }}
    WHERE order_status = 'PAID'
        AND order_date >= DATEADD(month, -12, CURRENT_DATE())
    GROUP BY 1
)

SELECT
    ds.sale_date,
    ds.order_count,
    ds.customer_count,
    ds.total_revenue,
    ds.total_items_sold,
    ds.unique_products_sold,
    
    -- Panier moyen
    ds.total_revenue / NULLIF(ds.order_count, 0) AS avg_basket_value,
    
    -- Taux d'annulation
    COALESCE(c.cancel_count, 0) AS canceled_orders,
    COALESCE(c.canceled_amount, 0) AS canceled_revenue,
    COALESCE(c.cancel_count, 0) * 100.0 / NULLIF(ds.order_count + COALESCE(c.cancel_count, 0), 0) AS cancellation_rate_pct,
    
    -- Métriques client
    cm.avg_order_value,
    cm.repeat_customer_rate,
    
    -- Growth metrics
    LAG(ds.total_revenue, 7) OVER (ORDER BY ds.sale_date) AS revenue_7d_ago,
    LAG(ds.order_count, 7) OVER (ORDER BY ds.sale_date) AS orders_7d_ago,
    
    -- Calculs dérivés
    CASE 
        WHEN DAYOFWEEK(ds.sale_date) IN (1, 7) THEN 'Weekend'
        ELSE 'Weekday'
    END AS day_type,
    
    CASE 
        WHEN MONTH(ds.sale_date) IN (12, 1, 2) THEN 'Winter'
        WHEN MONTH(ds.sale_date) IN (3, 4, 5) THEN 'Spring'
        WHEN MONTH(ds.sale_date) IN (6, 7, 8) THEN 'Summer'
        ELSE 'Autumn'
    END AS season

FROM daily_sales ds
LEFT JOIN cancellations c ON ds.sale_date = c.cancel_date
LEFT JOIN customer_metrics cm ON ds.sale_date = cm.metric_date
ORDER BY ds.sale_date DESC