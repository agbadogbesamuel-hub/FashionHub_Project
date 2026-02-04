-- models/staging/stg_products.sql

WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'PRODUCTS') }}
),

cleaned AS (
    SELECT
        id AS product_id,

        -- Nom 
        INITCAP(TRIM(name)) AS product_name,

        -- Catégorie : normalisation des typos
        CASE
            WHEN LOWER(category) IN ('shoe', 'shoes') THEN 'Shoes'
            WHEN LOWER(category) IN ('clothe', 'clothing') THEN 'Clothing'
            WHEN LOWER(category) IN ('access', 'accessories') THEN 'Accessories'
            WHEN LOWER(category) IN ('bag', 'bags') THEN 'Bags'
            WHEN category = '' OR category IS NULL THEN 'Unknown'
            ELSE INITCAP(TRIM(category))
        END AS category,

        -- Marque : correction des fautes 
        CASE
            WHEN brand IN ('Nikke') THEN 'Nike'
            WHEN brand IN ('Adiddas') THEN 'Adidas'
            WHEN brand IN ('Zarra') THEN 'Zara'
            WHEN brand = '' OR brand IS NULL THEN 'Unknown'
            ELSE INITCAP(TRIM(brand))
        END AS brand,

        -- Prix : négatif ou vide → NULL
        CASE
            WHEN price <= 0 OR price IS NULL THEN NULL
            ELSE TRY_TO_DECIMAL(price, 10, 2)
        END AS unit_price,

        -- Coût : doit être < prix, sinon NULL
        CASE
            WHEN cost <= 0 OR cost IS NULL OR cost > unit_price THEN NULL
            ELSE TRY_TO_DECIMAL(cost, 10, 2)
        END AS unit_cost,

        _ingested_at
    FROM source
),

validated AS (
    SELECT *
    FROM cleaned
    WHERE
        product_id IS NOT NULL
        AND unit_price IS NOT NULL
        AND unit_price > 0
)

SELECT * FROM validated