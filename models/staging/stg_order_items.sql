-- models/staging/stg_order_items.sql
WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'ORDER_ITEMS') }}
),

cleaned AS (
    SELECT
        order_id,
        product_id,

        -- Quantité négative ou invalide → NULL
        CASE
            WHEN TRY_TO_NUMBER(quantity) <= 0 THEN NULL
            ELSE TRY_TO_NUMBER(quantity)
        END AS quantity,

        -- Prix unitaire invalide → NULL
        CASE
            WHEN TRY_TO_DECIMAL(unit_price, 10, 2) <= 0 THEN NULL
            ELSE TRY_TO_DECIMAL(unit_price, 10, 2)
        END AS unit_price,

        -- Montant ligne recalculé
        TRY_TO_NUMBER(quantity) * TRY_TO_DECIMAL(unit_price, 10, 2) AS line_amount,

        _ingested_at
    FROM source
),

validated AS (
    SELECT *
    FROM cleaned
    WHERE
        order_id IS NOT NULL
        AND product_id IS NOT NULL
        AND quantity IS NOT NULL
        AND unit_price IS NOT NULL
)

SELECT * FROM validated
