-- =====================================================================
-- Fichier : data_generation/setup_all_data.sql
-- Script maître pour la création des tables RAW + validation
-- Auteur  : Josfrid Samuel Innocent
-- Date    : 27 janvier 2026
-- Projet  : FashionHub 
-- =====================================================================
-- Objectif :
--   - Créer toutes les tables RAW dans RAW_DATA
--   - Pas de transformation / contraintes (données brutes)
--   - Ajout métadonnées : _ingested_at + _file_name (audit)
--   - Automatisation de l'ingestion (Near Real-Time)
-- =====================================================================

-- 0. Positionnement
USE ROLE ACCOUNTADMIN;                  
USE DATABASE FASHIONHUB_DB;
USE SCHEMA RAW_DATA;

-- Warehouse pour ce script (XS suffit)
USE WAREHOUSE WH_INGESTION;           -- ← warehouse ingestion

-- =====================================================================
-- 1. TABLES STRUCTURÉES (CSV)
-- =====================================================================

CREATE OR REPLACE TABLE CUSTOMERS_RAW (
    id                  INTEGER,
    nom                 STRING,
    email               STRING,
    telephone           STRING,
    pays                STRING,
    date_inscription    DATE,
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Clients bruts depuis S3/structured/customers/customers.csv';

CREATE OR REPLACE TABLE PRODUCTS_RAW (
    id                  INTEGER,
    name                STRING,
    category            STRING,
    brand               STRING,
    price               NUMBER(10,2),
    cost                NUMBER(10,2),
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Produits bruts depuis S3/structured/products/products.csv';

CREATE OR REPLACE TABLE ORDERS_RAW (
    id                  INTEGER,
    customer_id         INTEGER,
    order_date          DATE,
    status              STRING,
    amount              NUMBER(12,2),
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Commandes brutes depuis S3/structured/orders/orders.csv';

CREATE OR REPLACE TABLE ORDER_ITEMS_RAW (
    order_id            INTEGER,
    product_id          INTEGER,
    quantity            INTEGER,
    unit_price          NUMBER(10,2),
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Lignes de commande brutes depuis S3/structured/order_items/order_items.csv';

-- =====================================================================
-- 2. TABLES SEMI-STRUCTURÉES (JSON / Avro) → tout en VARIANT
-- =====================================================================

CREATE OR REPLACE TABLE CLICKSTREAM_EVENTS_RAW (
     raw_event             VARIANT,
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Événements web depuis S3/semi_structured/clickstream/clickstream.json';

CREATE OR REPLACE TABLE PRODUCT_REVIEWS_RAW (
    raw_review             VARIANT,
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Avis clients depuis S3/semi_structured/reviews/product_reviews.json';

CREATE OR REPLACE TABLE API_LOGS_RAW (
    raw_log             VARIANT,
    _ingested_at        TIMESTAMP_NTZ   DEFAULT CURRENT_TIMESTAMP(),
    _file_name          STRING
)
COMMENT = 'Logs API depuis S3/semi_structured/api_logs/api_logs.avro)';


-- SNOWPIPE AUTO-INGESTION

-- ============================================================
-- 1. PIPE - CUSTOMERS (CSV)
-- ============================================================

CREATE OR REPLACE PIPE PIPE_CUSTOMERS_AUTO
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingestion customers CSV depuis S3'
AS
COPY INTO RAW_DATA.CUSTOMERS_RAW (
    id,
    nom,
    email,
    telephone,
    pays,
    date_inscription,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        METADATA$FILENAME
    FROM @STAGE_STRUCTURED_S3/customers/
)
FILE_FORMAT = FORMAT_CSV_FashionHub;

-- ============================================================
-- 2. PIPE - PRODUCTS (CSV)
-- ============================================================

CREATE OR REPLACE PIPE PIPE_PRODUCTS_AUTO
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingestion products CSV depuis S3'
AS
COPY INTO RAW_DATA.PRODUCTS_RAW (
    id,
    name,
    category,
    brand,
    price,
    cost,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        $6,
        METADATA$FILENAME
    FROM @STAGE_STRUCTURED_S3/products/
)
FILE_FORMAT = FORMAT_CSV_FashionHub;

-- ============================================================
-- 3. PIPE - ORDERS (CSV)
-- ============================================================

CREATE OR REPLACE PIPE PIPE_ORDERS_AUTO
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingestion orders CSV depuis S3'
AS
COPY INTO RAW_DATA.ORDERS_RAW (
    id,
    customer_id,
    order_date,
    status,
    amount,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        $5,
        METADATA$FILENAME
    FROM @STAGE_STRUCTURED_S3/orders/
)
FILE_FORMAT = FORMAT_CSV_FashionHub;

-- ============================================================
-- 4. PIPE - ORDER ITEMS (CSV)
-- ============================================================

CREATE OR REPLACE PIPE PIPE_ORDER_ITEMS_AUTO
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingestion order items CSV depuis S3'
AS
COPY INTO RAW_DATA.ORDER_ITEMS_RAW (
    order_id,
    product_id,
    quantity,
    unit_price,
    _file_name
)
FROM (
    SELECT
        $1,
        $2,
        $3,
        $4,
        METADATA$FILENAME
    FROM @STAGE_STRUCTURED_S3/order_items/
)
FILE_FORMAT = FORMAT_CSV_FashionHub;

-- ============================================================
-- 5. PIPE - API LOGS (AVRO)
-- ============================================================

CREATE OR REPLACE PIPE PIPE_API_LOGS_AUTO
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingestion API logs semi-structurés'
AS
COPY INTO RAW_DATA.API_LOGS_RAW (
    raw_log,
    _file_name
)
FROM (
    SELECT
        $1,
        METADATA$FILENAME
    FROM @STAGE_SEMI_S3/api_logs/
)
FILE_FORMAT = FORMAT_AVRO_FashionHub;

-- ============================================================
-- 6. PIPE - PRODUCT REVIEWS (JSON)
-- ============================================================
CREATE OR REPLACE PIPE PIPE_REVIEWS_AUTO
    AUTO_INGEST = TRUE
    AS
    COPY INTO RAW_DATA.PRODUCT_REVIEWS_RAW (raw_review, _file_name)
    FROM (
        SELECT $1, METADATA$FILENAME
        FROM @STAGE_SEMI_S3/reviews/
    )
    FILE_FORMAT = FORMAT_JSON_FashionHub
    ON_ERROR = 'CONTINUE';

-- ============================================================
-- 7. PIPE - CLICKSTREAM (JSON)
-- ============================================================

CREATE OR REPLACE PIPE PIPE_CLICKSTREAM_AUTO
    AUTO_INGEST = TRUE
    COMMENT = 'Auto-ingestion CLICKSTREAM JSON'
AS
COPY INTO RAW_DATA.CLICKSTREAM_EVENTS_RAW (
    raw_event,
    _file_name
)
FROM (
    SELECT
        $1,
        METADATA$FILENAME
    FROM @STAGE_SEMI_S3/clickstream/
)
FILE_FORMAT = FORMAT_JSON_FashionHub;

-- ---------------------------------------------------------------------
-- VÉRIFICATION DES PIPES et RÉCUPÉRATION DES CODES DE NOTIFICATION
-- ---------------------------------------------------------------------
SHOW PIPES IN SCHEMA RAW_DATA;

-- =====================================================================
-- 3. VALIDATION POST-CRÉATION (exécuter après chargement)
-- =====================================================================

-- Comptage des lignes (devrait être > 0 après Snowpipe)
-- SELECT 'CUSTOMERS_RAW'          AS table_name, COUNT(*) AS row_count FROM CUSTOMERS_RAW UNION ALL
-- SELECT 'PRODUCTS_RAW',          COUNT(*) FROM PRODUCTS_RAW UNION ALL
-- SELECT 'ORDERS_RAW',            COUNT(*) FROM ORDERS_RAW UNION ALL
-- SELECT 'ORDER_ITEMS_RAW',       COUNT(*) FROM ORDER_ITEMS_RAW UNION ALL
-- SELECT 'CLICKSTREAM_EVENTS_RAW',COUNT(*) FROM CLICKSTREAM_EVENTS_RAW UNION ALL
-- SELECT 'PRODUCT_REVIEWS_RAW',   COUNT(*) FROM PRODUCT_REVIEWS_RAW UNION ALL
-- SELECT 'API_LOGS_RAW',          COUNT(*) FROM API_LOGS_RAW
-- ORDER BY 1;

-- -- Contrôles qualité rapides (anomalies brutes)
-- SELECT 'CUSTOMERS - emails sans @' AS check, COUNT(*) FROM CUSTOMERS_RAW WHERE email NOT LIKE '%@%';
-- SELECT 'ORDERS - montant <= 0'     AS check, COUNT(*) FROM ORDERS_RAW WHERE amount <= 0 OR amount IS NULL;