-- models/staging/stg_customers.sql
{{ config(
    materialized='view',
    schema='STAGING',
    tags=['staging', 'customers']
) }}

WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'CUSTOMERS') }}
),

cleaned AS (
    SELECT
        -- ID unique
        id AS customer_id,

        -- Nettoyage nom (trim + title case)
        INITCAP(TRIM(nom)) AS customer_name,

        -- Email : lower + trim + suppression espaces
        LOWER(REGEXP_REPLACE(TRIM(email), '\\s+', '')) AS email,

        -- Téléphone : garde seulement chiffres et +
        REGEXP_REPLACE(telephone, '[^0-9+]', '') AS telephone_clean,

        -- Pays : normalisation
        UPPER(
            CASE pays
                WHEN 'France' THEN 'FR'
                WHEN 'usa' THEN 'US'
                WHEN 'United Kingdom' THEN 'GB'
                WHEN 'Allemagne' THEN 'DE'
                WHEN 'Espagne' THEN 'ES'
                ELSE pays
            END
        ) AS country,

        -- Date inscription : conversion safe
        TRY_TO_DATE(date_inscription) AS signup_date,

        -- Métadonnées d'ingestion
        _ingested_at,
        _file_name,

        -- Hash pour détection doublons futurs
        MD5(CONCAT_WS('|', id, email, telephone_clean)) AS record_hash

    FROM source
),

validated AS (
    SELECT *
    FROM cleaned
    WHERE 
        customer_id IS NOT NULL
        AND email LIKE '%@%'
        AND signup_date <= CURRENT_DATE()
)

SELECT * FROM validated