-- models/marts/fct_sales.sql

SELECT
    oi.order_id,
    oi.product_id,
    o.customer_id,
    o.order_date,
    o.order_status,
    oi.quantity,
    oi.unit_price,
    oi.line_amount,
    p.category,
    p.brand,
    c.country,
    (oi.line_amount - (oi.quantity * p.unit_cost)) AS line_margin,
    oi._ingested_at
FROM {{ ref('stg_order_items') }} oi
INNER JOIN {{ ref('stg_orders') }} o 
    ON oi.order_id = o.order_id
INNER JOIN {{ ref('stg_products') }} p 
    ON oi.product_id = p.product_id
INNER JOIN {{ ref('stg_customers') }} c 
    ON o.customer_id = c.customer_id
