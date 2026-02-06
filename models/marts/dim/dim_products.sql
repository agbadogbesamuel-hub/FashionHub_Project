-- models/marts/dim_products.sql
{{ config(materialized='table') }}

SELECT
    product_id,
    product_name,
    category,
    brand,
    
    -- Prix et enrichissements demandés
    unit_price,
    unit_cost,
    (unit_price - unit_cost) AS unit_margin,
    ROUND((unit_price - unit_cost) / NULLIF(unit_price, 0) * 100, 2) AS margin_percentage,
    
    -- Métadonnées dbt
    _ingested_at AS loaded_at
FROM {{ ref('stg_products') }}