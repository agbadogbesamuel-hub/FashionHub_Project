-- models/staging/stg_daily_metrics.sql
{{ config(
    materialized='table',
    tags=['staging', 'parquet', 'analytics']
) }}

WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'DAILY_METRICS_PARQUET') }}
),

cleaned AS (
    SELECT
        date::DATE AS metric_date,
        UPPER(TRIM(country)) AS country_raw,
        category,
        device,
        pageviews,
        unique_visitors,
        orders,
        revenue,
        conversion_rate,
        avg_session_duration,
        bounce_rate
    FROM source
    WHERE date IS NOT NULL
),

with_country AS (
    SELECT
        c.*,
        COALESCE(
            cnt.country_name,
            CASE 
                WHEN c.country_raw IN ('USA', 'US') THEN 'United States'
                WHEN c.country_raw IN ('UK', 'GB') THEN 'United Kingdom'
                ELSE c.country_raw
            END
        ) AS country,
        
        COALESCE(cnt.region, 'Unknown') AS region,
        COALESCE(cnt.country_code, c.country_raw) AS country_code
    FROM cleaned c
    LEFT JOIN {{ ref('countries') }} cnt
        ON c.country_raw = cnt.country_code
        OR UPPER(c.country_raw) = UPPER(cnt.country_name)
)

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
    
    -- Métriques calculées simples
    revenue / NULLIF(orders, 0) AS avg_order_value,
    pageviews / NULLIF(unique_visitors, 0) AS pages_per_visitor,
    
    -- Dimensions temporelles
    YEAR(metric_date) AS year,
    MONTH(metric_date) AS month,
    QUARTER(metric_date) AS quarter,
    DAYNAME(metric_date) AS day_name
    
FROM with_country
WHERE pageviews >= 0
    AND unique_visitors >= 0
    AND orders >= 0
    AND revenue >= 0