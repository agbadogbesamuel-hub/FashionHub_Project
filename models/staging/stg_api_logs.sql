-- models/staging/stg_api_logs.sql
WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'API_LOGS') }}
),

parsed AS (
    SELECT
        raw_log:log_id::STRING AS log_id,
        TRY_TO_TIMESTAMP(raw_log:timestamp::STRING) AS log_timestamp,
        raw_log:endpoint::STRING AS api_endpoint,
        raw_log:method::STRING AS http_method,
        raw_log:status_code::INTEGER AS status_code,
        raw_log:latency_ms::INTEGER AS latency_ms,
        raw_log:ip_address::STRING AS ip_address,
        raw_log:user_id::INTEGER AS user_id,
        raw_log:request:headers:Content_Type::STRING AS request_content_type,
        raw_log:request:body_size_bytes::INTEGER AS request_body_size_bytes,
        raw_log:response:response_size_bytes::INTEGER AS response_size_bytes,
        CASE
            WHEN status_code < 400 THEN 'SUCCESS'
            WHEN status_code < 500 THEN 'CLIENT_ERROR'
            ELSE 'SERVER_ERROR'
        END AS request_status,
        _ingested_at
    FROM source
    WHERE raw_log:log_id IS NOT NULL
),

validated AS (
    SELECT *
    FROM parsed
    WHERE
        log_id IS NOT NULL
        AND log_timestamp IS NOT NULL
        AND log_timestamp <= CURRENT_TIMESTAMP()
)

SELECT * FROM validated