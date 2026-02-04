-- models/staging/stg_reviews.sql
{{ config(materialized='view') }}

WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'PRODUCT_REVIEWS') }}
),

standardized AS (
    SELECT
        raw_review:review_id::STRING        AS review_id,
        raw_review:product_id::NUMBER       AS product_id,
        raw_review:customer_id::NUMBER      AS customer_id,
        raw_review:rating::NUMBER           AS rating,
        raw_review:review_text::STRING      AS review_text,
        raw_review:verified_purchase::BOOLEAN AS verified_purchase,
        TRY_TO_DATE(raw_review:review_date::STRING) AS review_date,

        UPPER(raw_review:metadata:sentiment::STRING)   AS sentiment,
        UPPER(raw_review:metadata:device::STRING)      AS device,
        UPPER(raw_review:metadata:app_version::STRING) AS app_version,

        UPPER(raw_review:metadata:region::STRING) AS region_code,
        _ingested_at
    FROM source
),

with_region AS (
    SELECT
        s.*,
        r.region_name
    FROM standardized s
    LEFT JOIN {{ ref('regions') }} r
        ON s.region_code = r.region_code
),

validated AS (
    SELECT
        review_id,
        product_id,
        customer_id,
        rating,
        UPPER(
            COALESCE(
                NULLIF(TRIM(review_text), ''),
                'No Comment'
            )
        ) AS review_text,
        verified_purchase,
        review_date,
        sentiment,
        device,
        app_version,
        UPPER(COALESCE(region_name, 'Unknown')) AS region,
        _ingested_at
    FROM with_region
    WHERE
        review_id IS NOT NULL
        AND rating BETWEEN 1 AND 5
        AND review_date IS NOT NULL
        AND review_date <= CURRENT_DATE()
)

SELECT * FROM validated
