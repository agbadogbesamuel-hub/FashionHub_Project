-- models/marts/dim_products.sql
{{ config(materialized='table') }}

SELECT
    product_id,
    product_name,
    category,
    brand,
    unit_price,
    unit_cost,
    (unit_price - unit_cost) AS margin,
    _ingested_at
FROM {{ ref('stg_products') }}