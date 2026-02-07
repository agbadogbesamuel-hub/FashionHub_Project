-- models/reports/report_customer_segmentation.sql
WITH customer_orders AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.country,
        c.region,
        c.signup_date,
        
        -- Dernière commande
        MAX(o.order_date) AS last_order_date,
        
        -- Nombre total de commandes
        COUNT(DISTINCT o.order_id) AS total_orders,
        
        -- Montant total dépensé
        SUM(o.order_amount) AS lifetime_value,
        
        -- Nombre de jours depuis dernière commande
        DATEDIFF('day', MAX(o.order_date), CURRENT_DATE()) AS days_since_last_order,
        
        -- Nombre de jours depuis inscription
        DATEDIFF('day', c.signup_date, CURRENT_DATE()) AS customer_age_days

    FROM {{ ref('stg_customers') }} c
    LEFT JOIN {{ ref('stg_orders') }} o
        ON c.customer_id = o.customer_id
        AND o.order_status = 'PAID'
    GROUP BY 1, 2, 3, 4, 5
),

customer_segments AS (
    SELECT
        *,
        
        -- Segmentation RFM (Recency, Frequency, Monetary)
        CASE 
            WHEN days_since_last_order <= 30 THEN 'ACTIVE'
            WHEN days_since_last_order <= 90 THEN 'WARM'
            WHEN days_since_last_order <= 180 THEN 'COLD'
            ELSE 'DORMANT'
        END AS recency_segment,
        
        CASE 
            WHEN total_orders >= 10 THEN 'VIP'
            WHEN total_orders >= 5 THEN 'LOYAL'
            WHEN total_orders >= 2 THEN 'REGULAR'
            WHEN total_orders = 1 THEN 'ONE_TIME'
            ELSE 'NO_PURCHASE'
        END AS frequency_segment,
        
        CASE 
            WHEN lifetime_value >= 1000 THEN 'HIGH_VALUE'
            WHEN lifetime_value >= 500 THEN 'MEDIUM_VALUE'
            WHEN lifetime_value >= 100 THEN 'LOW_VALUE'
            ELSE 'NO_VALUE'
        END AS monetary_segment,
        
        -- Segmentation par ancienneté
        CASE 
            WHEN customer_age_days <= 90 THEN 'NEW (<3m)'
            WHEN customer_age_days <= 365 THEN 'ESTABLISHED (3-12m)'
            WHEN customer_age_days <= 730 THEN 'LOYAL (1-2y)'
            ELSE 'VETERAN (>2y)'
        END AS tenure_segment

    FROM customer_orders
),

geo_analysis AS (
    SELECT
        country,
        region,
        COUNT(DISTINCT customer_id) AS total_customers,
        COUNT(DISTINCT CASE WHEN total_orders > 0 THEN customer_id END) AS active_customers,
        SUM(lifetime_value) AS total_revenue_by_country,
        AVG(lifetime_value) AS avg_lifetime_value,
        AVG(total_orders) AS avg_orders_per_customer
    FROM customer_segments
    GROUP BY 1, 2
),

segment_summary AS (
    SELECT
        recency_segment,
        frequency_segment,
        monetary_segment,
        COUNT(*) AS customer_count,
        AVG(lifetime_value) AS avg_lifetime_value,
        AVG(total_orders) AS avg_orders,
        AVG(days_since_last_order) AS avg_days_since_last_order
    FROM customer_segments
    GROUP BY 1, 2, 3
)

SELECT
    -- Données client détaillées
    cs.customer_id,
    cs.customer_name,
    cs.country,
    cs.region,
    cs.signup_date,
    cs.last_order_date,
    cs.total_orders,
    cs.lifetime_value,
    cs.days_since_last_order,
    cs.customer_age_days,
    
    -- Segments
    cs.recency_segment,
    cs.frequency_segment,
    cs.monetary_segment,
    cs.tenure_segment,
    
    -- Scores composites
    CASE 
        WHEN cs.recency_segment = 'ACTIVE' AND cs.frequency_segment IN ('VIP', 'LOYAL') AND cs.monetary_segment = 'HIGH_VALUE'
        THEN 'PLATINUM'
        WHEN cs.recency_segment IN ('ACTIVE', 'WARM') AND cs.frequency_segment IN ('LOYAL', 'REGULAR') AND cs.monetary_segment IN ('HIGH_VALUE', 'MEDIUM_VALUE')
        THEN 'GOLD'
        WHEN cs.recency_segment IN ('ACTIVE', 'WARM') AND cs.total_orders > 0
        THEN 'SILVER'
        ELSE 'BRONZE'
    END AS customer_tier,
    
    -- Métriques géographiques
    ga.total_customers AS country_total_customers,
    ga.active_customers AS country_active_customers,
    ga.total_revenue_by_country,
    ga.avg_lifetime_value AS country_avg_lifetime_value,
    
    -- Métriques de segment
    ss.customer_count AS segment_customer_count,
    ss.avg_lifetime_value AS segment_avg_lifetime_value,
    ss.avg_orders AS segment_avg_orders
    
FROM customer_segments cs
LEFT JOIN geo_analysis ga ON cs.country = ga.country
LEFT JOIN segment_summary ss 
    ON cs.recency_segment = ss.recency_segment
    AND cs.frequency_segment = ss.frequency_segment
    AND cs.monetary_segment = ss.monetary_segment
ORDER BY cs.lifetime_value DESC, cs.days_since_last_order ASC