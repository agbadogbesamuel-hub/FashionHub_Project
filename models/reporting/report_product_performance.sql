-- models/reports/report_product_performance.sql
WITH product_sales AS (
    SELECT
        p.product_id,
        p.product_name,
        p.category,
        p.brand,
        p.unit_price,
        
        -- Sales metrics
        COUNT(DISTINCT oi.order_id) AS order_count,
        SUM(oi.quantity) AS quantity_sold,
        SUM(oi.quantity * oi.unit_price) AS total_revenue,
        COUNT(DISTINCT o.customer_id) AS customer_count

    FROM {{ ref('stg_products') }} p
    JOIN {{ ref('stg_order_items') }} oi ON p.product_id = oi.product_id
    JOIN {{ ref('stg_orders') }} o ON oi.order_id = o.order_id
    WHERE o.order_status = 'PAID'
    GROUP BY 1, 2, 3, 4, 5
),

product_reviews AS (
    SELECT
        product_id,
        COUNT(*) AS review_count,
        AVG(rating) AS avg_rating,
        SUM(CASE WHEN rating = 5 THEN 1 ELSE 0 END) AS five_star_count
    FROM {{ ref('stg_reviews') }}
    GROUP BY 1
),

combined AS (
    SELECT
        ps.*,
        COALESCE(pr.review_count, 0) AS review_count,
        pr.avg_rating,
        pr.five_star_count,
        
        -- Calculs
        ps.total_revenue / NULLIF(ps.quantity_sold, 0) AS avg_selling_price,
        ps.total_revenue / NULLIF(ps.order_count, 0) AS avg_order_value

    FROM product_sales ps
    LEFT JOIN product_reviews pr ON ps.product_id = pr.product_id
),

ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY category ORDER BY total_revenue DESC) AS revenue_rank_in_category,
        ROW_NUMBER() OVER (ORDER BY total_revenue DESC) AS global_revenue_rank,
        ROW_NUMBER() OVER (ORDER BY avg_rating DESC NULLS LAST) AS rating_rank
        
    FROM combined
    WHERE total_revenue > 0
)

SELECT
    product_id,
    product_name,
    category,
    brand,
    unit_price,
    order_count,
    quantity_sold,
    total_revenue,
    customer_count,
    review_count,
    avg_rating,
    five_star_count,
    avg_selling_price,
    avg_order_value,
    revenue_rank_in_category,
    global_revenue_rank,
    rating_rank,
    
    -- Performance tiers
    CASE 
        WHEN revenue_rank_in_category = 1 THEN 'CATEGORY_LEADER'
        WHEN revenue_rank_in_category <= 3 THEN 'TOP_SELLER'
        WHEN revenue_rank_in_category <= 10 THEN 'HIGH_PERFORMER'
        ELSE 'REGULAR'
    END AS performance_tier,
    
    CASE 
        WHEN avg_rating >= 4.5 THEN 'EXCELLENT'
        WHEN avg_rating >= 4.0 THEN 'VERY_GOOD'
        WHEN avg_rating >= 3.0 THEN 'GOOD'
        WHEN avg_rating IS NULL THEN 'NO_RATING'
        ELSE 'NEEDS_IMPROVEMENT'
    END AS rating_category

FROM ranked
ORDER BY total_revenue DESC