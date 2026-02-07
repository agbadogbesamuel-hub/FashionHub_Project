-- models/marts/dim_customers.sql
{{ config(materialized='table') }}

SELECT
    customer_id,
    customer_name,
    email,
    telephone,
    country,    
    region,                 
    signup_date,
    
    -- Enrichissements simples demandés
    DATEDIFF('day', signup_date, CURRENT_DATE()) AS days_since_signup,
    YEAR(signup_date) AS signup_year,
    MONTH(signup_date) AS signup_month,
    
    -- Métadonnées dbt
    _ingested_at AS loaded_at
FROM {{ ref('stg_customers') }}