-- models/staging/stg_suppliers.sql
WITH source AS (
    SELECT 
        supplier_xml::STRING as xml_string,
        _ingested_at
    FROM {{ source('raw_data', 'SUPPLIERS_XML') }}
    WHERE supplier_xml IS NOT NULL
),

-- Extraction
extracted AS (
    SELECT
        -- Supplier ID
        REGEXP_SUBSTR(xml_string, '<supplier_id>(.*?)</supplier_id>', 1, 1, 'i', 1) AS supplier_id,
        
        -- Name - méthode simplifiée
        TRIM(
            REGEXP_SUBSTR(xml_string, '<name>(.*?)</name>', 1, 1, 'i', 1)
        ) AS supplier_name_raw,
        
        -- Country
        REGEXP_SUBSTR(xml_string, '<country>(.*?)</country>', 1, 1, 'i', 1) AS country_code,
        
        -- Category
        REGEXP_SUBSTR(xml_string, '<category>(.*?)</category>', 1, 1, 'i', 1) AS category_raw,
        
        -- Status
        REGEXP_SUBSTR(xml_string, '<status>(.*?)</status>', 1, 1, 'i', 1) AS status_raw,
        
        -- Tier
        REGEXP_SUBSTR(xml_string, '<tier>(.*?)</tier>', 1, 1, 'i', 1) AS tier_raw,
        
        -- Email
        LOWER(TRIM(
            COALESCE(
                REGEXP_SUBSTR(xml_string, '<email>(.*?)</email>', 1, 1, 'i', 1),
                REGEXP_SUBSTR(xml_string, '<Email>(.*?)</Email>', 1, 1, 'i', 1)
            )
        )) AS contact_email,
        
        -- Phone - garder tel quel pour le moment
        TRIM(
            COALESCE(
                REGEXP_SUBSTR(xml_string, '<phone>(.*?)</phone>', 1, 1, 'i', 1),
                REGEXP_SUBSTR(xml_string, '<Phone>(.*?)</Phone>', 1, 1, 'i', 1)
            )
        ) AS contact_phone_raw,
        
        -- Performance
        TRY_CAST(REGEXP_SUBSTR(xml_string, '<delivery_rate>(.*?)</delivery_rate>', 1, 1, 'i', 1) AS FLOAT) AS delivery_rate,
        TRY_CAST(REGEXP_SUBSTR(xml_string, '<quality_score>(.*?)</quality_score>', 1, 1, 'i', 1) AS FLOAT) AS quality_score,
        TRY_CAST(REGEXP_SUBSTR(xml_string, '<response_time_hours>(.*?)</response_time_hours>', 1, 1, 'i', 1) AS INT) AS response_time_hours,
        
        -- Dates
        TRY_TO_DATE(REGEXP_SUBSTR(xml_string, '<contract_start>(.*?)</contract_start>', 1, 1, 'i', 1)) AS contract_start_date,
        TRY_TO_DATE(REGEXP_SUBSTR(xml_string, '<last_evaluation>(.*?)</last_evaluation>', 1, 1, 'i', 1)) AS last_evaluation_date,
        
        -- Product count
        REGEXP_COUNT(xml_string, '<product>', 1, 'i') AS product_count_raw,
        
        _ingested_at
        
    FROM source
    WHERE xml_string LIKE '%<supplier%'
),

-- Nettoyage SIMPLE
cleaned AS (
    SELECT
        -- Supplier ID
        UPPER(TRIM(supplier_id)) AS supplier_id,
        
        -- Supplier Name - nettoyer les tags
        INITCAP(
            REGEXP_REPLACE(supplier_name_raw, '</.*', '')
        ) AS supplier_name,
        
        -- Country
        UPPER(TRIM(country_code)) AS country_code,
        
        -- Category
        INITCAP(
            TRIM(REGEXP_REPLACE(category_raw, '</.*', ''))
        ) AS category,
        
        -- Status
        UPPER(
            TRIM(REGEXP_REPLACE(status_raw, '</.*', ''))
        ) AS status,
        
        -- Tier
        INITCAP(
            TRIM(REGEXP_REPLACE(tier_raw, '</.*', ''))
        ) AS tier,
        
        -- Email
        contact_email,
        
        -- Phone - NETTOYAGE des +33
        CASE 
            -- Supprimer +33 au début
            WHEN contact_phone_raw LIKE '+33%' 
            THEN '0' || SUBSTR(contact_phone_raw, 4)
            -- Supprimer 0033 au début
            WHEN contact_phone_raw LIKE '0033%'
            THEN '0' || SUBSTR(contact_phone_raw, 5)
            -- Supprimer +1 (US/Canada) si présent
            WHEN contact_phone_raw LIKE '+1%'
            THEN SUBSTR(contact_phone_raw, 3)
            -- Supprimer 001 (US/Canada) si présent
            WHEN contact_phone_raw LIKE '001%'
            THEN SUBSTR(contact_phone_raw, 4)
            -- Garder tel quel sinon
            ELSE contact_phone_raw
        END AS contact_phone_cleaned,
        
        -- Performance
        delivery_rate,
        quality_score,
        response_time_hours,
        
        -- Dates
        contract_start_date,
        last_evaluation_date,
        
        -- Product count
        GREATEST(0, COALESCE(product_count_raw, 0)) AS product_count,
        
        _ingested_at
        
    FROM extracted
    WHERE supplier_id IS NOT NULL 
        AND TRIM(supplier_id) != ''
),

-- Enrichir avec countries
with_country_info AS (
    SELECT
        c.*,
        COALESCE(cnt.country_name, c.country_code) AS country_name,
        COALESCE(cnt.region, 'Unknown') AS region,
        cnt.phone_code AS country_phone_code
    FROM cleaned c
    LEFT JOIN {{ ref('countries') }} cnt
        ON c.country_code = cnt.country_code
),

-- Final avec phone formaté
final AS (
    SELECT
        supplier_id,
        supplier_name,
        country_code,
        country_name,
        region,
        category,
        status,
        tier,
        contact_email,
        
        -- Téléphone FINAL avec format international si on a le phone_code
        CASE 
            WHEN country_phone_code IS NOT NULL 
                 AND contact_phone_cleaned NOT LIKE '+%'
                 AND contact_phone_cleaned NOT LIKE '00%'
            THEN '+' || country_phone_code || 
                 -- Enlever le 0 initial si présent
                 CASE 
                     WHEN contact_phone_cleaned LIKE '0%' 
                     THEN SUBSTR(contact_phone_cleaned, 2)
                     ELSE contact_phone_cleaned
                 END
            -- Sinon garder tel quel
            ELSE contact_phone_cleaned
        END AS contact_phone,
        
        delivery_rate,
        quality_score,
        response_time_hours,
        contract_start_date,
        last_evaluation_date,
        product_count,
        
        -- Calculs
        DATEDIFF('day', contract_start_date, CURRENT_DATE()) AS contract_age_days,
        CASE 
            WHEN last_evaluation_date IS NOT NULL 
            THEN DATEDIFF('month', last_evaluation_date, CURRENT_DATE())
            ELSE NULL
        END AS months_since_evaluation,
        
        -- Performance
        CASE 
            WHEN delivery_rate >= 95 AND quality_score >= 4.5 THEN 'EXCELLENT'
            WHEN delivery_rate >= 90 AND quality_score >= 4.0 THEN 'GOOD'
            WHEN delivery_rate >= 80 THEN 'AVERAGE'
            WHEN delivery_rate IS NULL OR quality_score IS NULL THEN 'UNKNOWN'
            ELSE 'NEEDS_IMPROVEMENT'
        END AS performance_rating,
        
        -- Status business
        CASE 
            WHEN status = 'ACTIVE' 
                AND contract_start_date <= CURRENT_DATE()
                AND (last_evaluation_date IS NULL OR last_evaluation_date >= DATEADD(month, -12, CURRENT_DATE()))
                THEN 'VALID'
            WHEN status IN ('INACTIVE', 'SUSPENDED') THEN 'INACTIVE'
            WHEN status = 'PENDING' THEN 'PENDING_APPROVAL'
            ELSE 'UNKNOWN'
        END AS validity_status,
        
        _ingested_at
        
    FROM with_country_info
    WHERE supplier_id IS NOT NULL
        AND contract_start_date IS NOT NULL
        AND contract_start_date <= CURRENT_DATE()
)

SELECT * FROM final
ORDER BY supplier_id