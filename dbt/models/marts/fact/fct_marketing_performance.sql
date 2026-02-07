-- models/marts/fct_marketing_performance.sql
{{ config(materialized='table') }}

SELECT
    metric_date,
    country,
    region,
    category,
    device,
    pageviews,
    unique_visitors,
    orders,
    revenue,
    conversion_rate,
    avg_session_duration,
    bounce_rate,
    avg_order_value,
    pages_per_visitor,
    year,
    month,
    quarter,
    day_name
FROM {{ ref('stg_daily_metrics') }}