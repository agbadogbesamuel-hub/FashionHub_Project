-- models/reporting/report_marketing_roi.sql
WITH daily_metrics AS (
    SELECT
        metric_date,
        country,
        category,
        device,
        pageviews,
        unique_visitors,
        orders,
        revenue,
        conversion_rate
    FROM {{ ref('stg_daily_metrics') }}
),

kpi_calculations AS (
    SELECT
        metric_date,
        country,
        category,
        device,
        pageviews,
        unique_visitors,
        orders,
        revenue,
        conversion_rate,
        
        -- ROI simulation
        revenue * 0.25 AS marketing_cost,
        revenue - (revenue * 0.25) AS net_profit,
        
        -- Conversion rates
        orders * 100.0 / NULLIF(pageviews, 0) AS view_to_order_pct,
        orders * 100.0 / NULLIF(unique_visitors, 0) AS visitor_conversion_pct
        
    FROM daily_metrics
),

aggregated AS (
    SELECT
        DATE_TRUNC('week', metric_date) AS week_start,
        country,
        category,
        device,
        SUM(pageviews) AS weekly_pageviews,
        SUM(unique_visitors) AS weekly_visitors,
        SUM(orders) AS weekly_orders,
        SUM(revenue) AS weekly_revenue,
        SUM(marketing_cost) AS weekly_cost,
        SUM(net_profit) AS weekly_profit,
        AVG(conversion_rate) AS avg_conversion_rate
    FROM kpi_calculations
    GROUP BY 1, 2, 3, 4
),

roi_calculations AS (
    SELECT
        *,
        weekly_profit - weekly_cost AS net_profit_after_cost,
        CASE 
            WHEN weekly_cost > 0 
            THEN (weekly_profit * 100.0) / weekly_cost 
            ELSE 0 
        END AS roi_percentage,
        
        -- Cost per metrics
        weekly_cost / NULLIF(weekly_orders, 0) AS cost_per_order,
        weekly_cost / NULLIF(weekly_visitors, 0) AS cost_per_visitor
        
    FROM aggregated
)

SELECT
    week_start,
    country,
    category,
    device,
    weekly_pageviews,
    weekly_visitors,
    weekly_orders,
    weekly_revenue,
    weekly_cost,
    weekly_profit,
    net_profit_after_cost,
    roi_percentage,
    avg_conversion_rate,
    cost_per_order,
    cost_per_visitor,
    
    -- Performance analysis
    CASE 
        WHEN roi_percentage > 200 THEN 'EXCELLENT_ROI'
        WHEN roi_percentage > 100 THEN 'GOOD_ROI'
        WHEN roi_percentage > 0 THEN 'POSITIVE_ROI'
        ELSE 'NEGATIVE_ROI'
    END AS roi_category,
    
    CASE 
        WHEN avg_conversion_rate > 5 THEN 'HIGH_CONVERSION'
        WHEN avg_conversion_rate > 2 THEN 'MEDIUM_CONVERSION'
        ELSE 'LOW_CONVERSION'
    END AS conversion_category,
    
    -- Recommendations
    CASE 
        WHEN roi_percentage < 0 THEN 'INVESTIGATE_COSTS'
        WHEN avg_conversion_rate < 1 THEN 'OPTIMIZE_CONVERSION'
        WHEN cost_per_order > 100 THEN 'REDUCE_COST_PER_ACQUISITION'
        ELSE 'MAINTAIN_STRATEGY'
    END AS recommendation,
    
    CURRENT_TIMESTAMP() AS generated_at
    
FROM roi_calculations
ORDER BY week_start DESC, roi_percentage DESC