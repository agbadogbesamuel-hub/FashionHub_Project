-- models/marts/fct_sales.sql
{{ config(materialized='table') }}

SELECT
    -- Grain = ligne de commande
    oi.order_id,
    oi.product_id,
    o.customer_id,
    
    -- Dates et statut
    o.order_date,
    o.order_status,
    
    -- Quantités et montants
    oi.quantity,
    oi.unit_price,
    oi.line_amount,
    
    -- Dimensions enrichies
    p.category,
    p.brand,
    c.country,
    c.region,
    
    -- Métriques calculées
    (oi.line_amount - (oi.quantity * p.unit_cost)) AS line_margin,
    
    -- Métadonnées dbt
    GREATEST(o._ingested_at, oi._ingested_at, p._ingested_at, c._ingested_at) AS loaded_at
FROM {{ ref('stg_order_items') }} oi
INNER JOIN {{ ref('stg_orders') }} o 
    ON oi.order_id = o.order_id
INNER JOIN {{ ref('stg_products') }} p 
    ON oi.product_id = p.product_id
INNER JOIN {{ ref('stg_customers') }} c 
    ON o.customer_id = c.customer_id