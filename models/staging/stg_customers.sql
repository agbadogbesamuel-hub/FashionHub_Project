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
        -- On extrait UNIQUEMENT les chiffres du téléphone (on vire +, 00, etc.)
        REGEXP_REPLACE(TRIM(telephone), '[^0-9]', '') AS phone_digits,
        UPPER(TRIM(pays)) AS country_input,
        TRY_TO_DATE(date_inscription) AS signup_date,
        _ingested_at
    FROM source
),

with_country_info AS (
    SELECT
        s.*,
        c.country_name,
        c.phone_code,
        c.region AS region_from_seed
    FROM standardized s
    LEFT JOIN {{ ref('countries') }} c
        ON s.country_input = c.country_code
        OR s.country_input = UPPER(c.country_name)
        -- Gestion des cas spécifiques comme 'Bénin' (accents) ou 'USA'
        OR (s.country_input IN ('BÉNIN', 'BJ') AND c.country_code = 'BJ')
        OR (s.country_input IN ('USA', 'US', 'UNITED STATES') AND c.country_code = 'US')
),

phone_reconstruction AS (
    SELECT
        *,
        -- On prend les 9 derniers chiffres pour éviter de garder l'ancien mauvais code pays
        RIGHT(phone_digits, 9) AS phone_suffix
    FROM with_country_info
),

final_cleaning AS (
    SELECT
        customer_id,
        customer_name,
        /* Email */
        CASE
            WHEN email NOT LIKE '%@%' OR LENGTH(email) < 5 THEN NULL
            WHEN email LIKE '%gmial.com' THEN REPLACE(email, 'gmial.com', 'gmail.com')
            WHEN email LIKE '%yaho.fr'  THEN REPLACE(email, 'yaho.fr', 'yahoo.fr')
            WHEN email LIKE '%hotmai.com' THEN REPLACE(email, 'hotmai.com', 'hotmail.com')
            ELSE email
        END AS email,

        -- TELEPHONE
        CASE
            WHEN phone_digits IS NULL OR phone_digits = '' THEN NULL
            -- Si on a trouvé le pays, on force le bon code pays + les 9 derniers chiffres
            WHEN phone_code IS NOT NULL THEN '+' || phone_code || phone_suffix
            -- Si pays inconnu, on garde le numéro d'origine avec un + devant
            ELSE '+' || phone_digits
        END AS telephone,

        COALESCE(country_name, 'Unknown') AS country,
        CASE
            WHEN signup_date > CURRENT_DATE() THEN NULL
            ELSE signup_date
        END AS signup_date,
        _ingested_at
    FROM phone_reconstruction
),
deduplicated AS (
    SELECT 
        *,
        ROW_NUMBER() OVER (
            PARTITION BY email 
            ORDER BY signup_date DESC, _ingested_at DESC
        ) as row_num
    FROM final_cleaning
    WHERE email IS NOT NULL 
)

SELECT 
    customer_id,
    customer_name,
    email,
    telephone,
    country,
    signup_date,
    _ingested_at
FROM deduplicated
