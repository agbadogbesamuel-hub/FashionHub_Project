-- models/staging/stg_clickstream.sql
{{ config(
    materialized='table',
    tags=['cleaning', 'clickstream']
) }}

WITH source AS (
    SELECT
        raw_event,
        _ingested_at
    FROM {{ source('raw_data', 'CLICKSTREAM_EVENTS') }}
    WHERE raw_event IS NOT NULL
),

parsed AS (
    SELECT
        raw_event:event_id::STRING  AS event_id,
        UPPER(raw_event:event_type::STRING) AS event_type,
        raw_event:timestamp::TIMESTAMP_NTZ AS event_timestamp,

        -- Pour un NUMBER, -1 ou 0 pour désigner l'anonyme
        COALESCE(raw_event:user:id::NUMBER, -1) AS user_id,
        
        -- Pour un STRING, 'ANONYMOUS' 
        COALESCE(raw_event:user:session_id::STRING, 'UNKNOWN_SESSION') AS session_id,

        raw_event:product:product_id::NUMBER AS product_id,
        ROUND(raw_event:product:price::NUMBER, 2) AS product_price,

        UPPER(raw_event:device:type::STRING)    AS device_type,
        UPPER(raw_event:device:os::STRING)      AS device_os,
        UPPER(raw_event:device:browser::STRING) AS browser,

        -- Le champ brut du JSON
        UPPER(TRIM(raw_event:geo:country::STRING)) AS country_input,
        _ingested_at
    FROM source
),

-- Normalisation SIMPLE avec le seed (sans country_raw)
with_country AS (
    SELECT
        p.*,
        -- On essaie de matcher country_input avec country_code OU country_name
        COALESCE(
            -- 1. Match direct avec country_code
            c1.country_name,
            
            -- 2. Match avec country_name (exact)
            c2.country_name,
            
            -- 3. Cas spéciaux pour les variations
            CASE 
                WHEN p.country_input IN ('USA', 'U.S.A', 'U.S', 'AMERICA') THEN 'United States'
                WHEN p.country_input IN ('UK', 'ENGLAND', 'BRITAIN') THEN 'United Kingdom'
                WHEN p.country_input = 'BÉNIN' THEN 'Benin'
                WHEN p.country_input = 'SÉNÉGAL' THEN 'Senegal'
                WHEN p.country_input = 'ALLEMAGNE' THEN 'Germany'
                WHEN p.country_input = 'ESPAGNE' THEN 'Spain'
                WHEN p.country_input = 'MAROC' THEN 'Morocco'
                WHEN p.country_input = 'BRÉSIL' THEN 'Brazil'
                WHEN p.country_input = 'JAPON' THEN 'Japan'
                WHEN p.country_input = 'CHINE' THEN 'China'
                ELSE 'Unknown'
            END
        ) AS country,
        
        -- Récupérer aussi le country_code
        COALESCE(
            c1.country_code,
            c2.country_code,
            CASE 
                WHEN p.country_input IN ('USA', 'U.S.A', 'U.S', 'AMERICA') THEN 'US'
                WHEN p.country_input IN ('UK', 'ENGLAND', 'BRITAIN') THEN 'GB'
                WHEN p.country_input = 'BÉNIN' THEN 'BJ'
                WHEN p.country_input = 'SÉNÉGAL' THEN 'SN'
                WHEN p.country_input = 'ALLEMAGNE' THEN 'DE'
                WHEN p.country_input = 'ESPAGNE' THEN 'ES'
                WHEN p.country_input = 'MAROC' THEN 'MA'
                WHEN p.country_input = 'BRÉSIL' THEN 'BR'
                WHEN p.country_input = 'JAPON' THEN 'JP'
                WHEN p.country_input = 'CHINE' THEN 'CN'
                ELSE 'UNKNOWN'
            END
        ) AS country_code,
        
        -- Récupérer la région
        COALESCE(
            c1.region,
            c2.region,
            'Unknown'
        ) AS region
    FROM parsed p
    LEFT JOIN {{ ref('countries') }} c1
        ON p.country_input = c1.country_code
    LEFT JOIN {{ ref('countries') }} c2
        ON p.country_input = UPPER(c2.country_name)
),

-- Validation finale
validated AS (
    SELECT 
        event_id,
        product_id,
        user_id,              
        session_id,
        country,
        region,
        event_type,
        product_price,
        device_type,
        device_os,
        browser, 
        event_timestamp,                                                 
        _ingested_at
    FROM with_country
    WHERE
        event_id IS NOT NULL
        AND event_type IS NOT NULL
        AND event_timestamp IS NOT NULL
        AND event_timestamp <= CURRENT_TIMESTAMP()
)

SELECT * FROM validated