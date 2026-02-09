-- models/staging/stg_customers.sql
{{ config(
    materialized='table',
    tags=['cleaning', 'customers']
) }}

WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'CUSTOMERS') }}
),

standardized AS (
    SELECT
        id AS customer_id,
        INITCAP(TRIM(nom)) AS customer_name,
        LOWER(TRANSLATE(TRIM(email), 
            'áàâäãåçéèêëíìîïñóòôöõúùûüýÿ', 
            'aaaaaaceeeeiiiinooooouuuuyy')) AS email,
        -- On extrait UNIQUEMENT les chiffres du téléphone
        REGEXP_REPLACE(TRIM(telephone), '[^0-9]', '') AS phone_digits,
        UPPER(TRIM(pays)) AS country_input,
        TRY_TO_DATE(date_inscription) AS signup_date,
        _ingested_at
    FROM source
),

-- SIMPLIFICATION : jointure plus propre
with_country_info AS (
    SELECT
        s.*,
        -- Jointure plus simple et efficace
        COALESCE(
            c1.country_name,
            c2.country_name,
            CASE 
                WHEN s.country_input IN ('USA', 'U.S.A', 'U.S', 'AMERICA') THEN 'United States'
                WHEN s.country_input IN ('UK', 'ENGLAND', 'BRITAIN') THEN 'United Kingdom'
                WHEN s.country_input = 'BÉNIN' THEN 'Benin'
                WHEN s.country_input = 'SÉNÉGAL' THEN 'Senegal'
                WHEN s.country_input = 'ALLEMAGNE' THEN 'Germany'
                WHEN s.country_input = 'ESPAGNE' THEN 'Spain'
                WHEN s.country_input = 'MAROC' THEN 'Morocco'
                WHEN s.country_input = 'BRÉSIL' THEN 'Brazil'
                WHEN s.country_input = 'JAPON' THEN 'Japan'
                WHEN s.country_input = 'CHINE' THEN 'China'
                ELSE 'Unknown'
            END
        ) AS country_name,
        
        COALESCE(
            c1.phone_code,
            c2.phone_code
        ) AS phone_code,
        
        COALESCE(
            c1.region,
            c2.region,
            'Unknown'
        ) AS region_from_seed,
        
        COALESCE(
            c1.country_code,
            c2.country_code,
            CASE 
                WHEN s.country_input IN ('USA', 'U.S.A', 'U.S', 'AMERICA') THEN 'US'
                WHEN s.country_input IN ('UK', 'ENGLAND', 'BRITAIN') THEN 'GB'
                WHEN s.country_input = 'BÉNIN' THEN 'BJ'
                WHEN s.country_input = 'SÉNÉGAL' THEN 'SN'
                WHEN s.country_input = 'ALLEMAGNE' THEN 'DE'
                WHEN s.country_input = 'ESPAGNE' THEN 'ES'
                WHEN s.country_input = 'MAROC' THEN 'MA'
                WHEN s.country_input = 'BRÉSIL' THEN 'BR'
                WHEN s.country_input = 'JAPON' THEN 'JP'
                WHEN s.country_input = 'CHINE' THEN 'CN'
                ELSE 'UNKNOWN'
            END
        ) AS country_code
    FROM standardized s
    LEFT JOIN {{ ref('countries') }} c1
        ON s.country_input = c1.country_code
    LEFT JOIN {{ ref('countries') }} c2
        ON s.country_input = UPPER(c2.country_name)
),

-- Reconstruction téléphone (simplifiée)
phone_reconstruction AS (
    SELECT
        *,
        -- Reconstruction du téléphone
        CASE
            WHEN phone_digits IS NULL OR phone_digits = '' THEN NULL
            WHEN phone_code IS NOT NULL THEN 
                '+' || phone_code || 
                -- Prendre les derniers chiffres (8 pour BJ/SN, 9 pour autres)
                RIGHT(phone_digits, 
                    CASE WHEN country_code IN ('BJ', 'SN') THEN 8 ELSE 9 END)
            ELSE '+' || phone_digits
        END AS telephone
    FROM with_country_info
),

final_cleaning AS (
    SELECT
        customer_id,
        customer_name,
        
        /* Email - correction des fautes */
        CASE
            WHEN email NOT LIKE '%@%.%' OR LENGTH(email) < 5 THEN NULL
            WHEN email LIKE '%gmial.com' THEN REPLACE(email, 'gmial.com', 'gmail.com')
            WHEN email LIKE '%gmal.com' THEN REPLACE(email, 'gmal.com', 'gmail.com')
            WHEN email LIKE '%gmaill.com' THEN REPLACE(email, 'gmaill.com', 'gmail.com')
            WHEN email LIKE '%yaho.fr' THEN REPLACE(email, 'yaho.fr', 'yahoo.fr')
            WHEN email LIKE '%yaho.com' THEN REPLACE(email, 'yaho.com', 'yahoo.com')
            WHEN email LIKE '%hotmai.com' THEN REPLACE(email, 'hotmai.com', 'hotmail.com')
            WHEN email LIKE '%hotmal.com' THEN REPLACE(email, 'hotmal.com', 'hotmail.com')
            WHEN email LIKE '%oulook.fr' THEN REPLACE(email, 'oulook.fr', 'outlook.fr')
            WHEN email LIKE '%outlok.com' THEN REPLACE(email, 'outlok.com', 'outlook.com')
            ELSE email
        END AS email,

        telephone,
        country_name AS country,
        region_from_seed AS region,
        
        CASE
            WHEN signup_date > CURRENT_DATE() THEN NULL
            ELSE signup_date
        END AS signup_date,
        _ingested_at
    FROM phone_reconstruction
)

, deduplicated AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (
            PARTITION BY email  -- SEULEMENT sur email exact
            ORDER BY signup_date DESC, _ingested_at DESC
        ) as row_num
    FROM final_cleaning
    WHERE email IS NOT NULL  -- Seulement les clients avec email
)

SELECT 
    customer_id,
    customer_name,
    email,
    telephone,
    country,
    region,
    signup_date,
    _ingested_at
FROM deduplicated