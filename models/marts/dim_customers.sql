-- models/marts/dim_customers.sql
{{ config(materialized='table') }}

SELECT
    customer_id,
    customer_name,
    email,
    telephone,
    country,
    signup_date,
    DATEDIFF('day', signup_date, CURRENT_DATE()) AS days_since_signup,
    _ingested_at
FROM {{ ref('stg_customers') }}
