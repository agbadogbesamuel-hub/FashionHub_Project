-- models/marts/fct_reviews.sql
{{ config(materialized='table') }}

SELECT
    product_id,
    
    -- Agrégats demandés
    AVG(rating) AS avg_rating,
    COUNT(*) AS review_count,
    SUM(CASE WHEN rating >= 4 THEN 1 ELSE 0 END) AS positive_reviews_count,
    SUM(CASE WHEN verified_purchase THEN 1 ELSE 0 END) AS verified_reviews_count,
    
    -- Dates extrêmes
    MIN(review_date) AS first_review_date,
    MAX(review_date) AS last_review_date,
    
    -- Métadonnées dbt
    MAX(_ingested_at) AS loaded_at
FROM {{ ref('stg_reviews') }}
GROUP BY product_id