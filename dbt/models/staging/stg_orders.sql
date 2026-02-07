-- models/staging/stg_orders.sql
WITH source AS (
    SELECT *
    FROM {{ source('raw_data', 'ORDERS') }}
),

cleaned AS (
    SELECT
        id AS order_id,
        customer_id,

        TRY_TO_DATE(order_date) AS order_date,

        -- Normalisation des statuts
        UPPER(
            CASE 
                WHEN status IN ('PAID', 'paid') THEN 'PAID'
                WHEN status IN ('SHIPPED', 'shipping') THEN 'SHIPPED'
                WHEN status IN ('CANCELLED', 'Canceled') THEN 'CANCELLED'
                WHEN status IN ('CREATED', 'created') THEN 'CREATED'
                ELSE TRIM(status)
            END
        ) AS order_status,

        -- Montant invalide → NULL
        CASE
            WHEN TRY_TO_DECIMAL(amount, 12, 2) < 0 THEN NULL
            ELSE TRY_TO_DECIMAL(amount, 12, 2)
        END AS order_amount,

        _ingested_at
    FROM source
),

validated AS (
    SELECT *
    FROM cleaned
    WHERE
        order_id IS NOT NULL
        AND customer_id IS NOT NULL
        AND order_date IS NOT NULL
        AND order_date <= CURRENT_DATE()
)

SELECT * FROM validated