-- models/staging/stg_clickstream.sql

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

        UPPER(raw_event:geo:country::STRING) AS country_code,
        _ingested_at
    FROM source
),

with_country AS (
    SELECT
        p.*,
        COALESCE(c.country_name, 'Unknown') AS country
    FROM parsed p
    LEFT JOIN {{ ref('countries') }} c
        ON p.country_code = c.country_code
),


validated AS (
    SELECT 
        event_id,
        product_id,
        user_id,              
        session_id,
         country,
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