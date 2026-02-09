-- ==========================================
-- MODULE 5 : SÉCURITÉ, GOUVERNANCE ET PARTAGE DES DONNÉES
-- Plateforme FashionHub Analytics
-- Auteur : Josfrid Samuel Innocent AGBADOGBE
-- Date : Janvier 2026
-- ==========================================

-- ==========================================
-- 0. ARCHITECTURE DES SCHÉMAS
-- ==========================================

/*
FASHIONHUB_DB
├── RAW_DATA              (Snowflake natif - Snowpipe)
│   ├── CUSTOMERS         (données brutes chargées via Snowpipe)
│   ├── ORDERS
│   ├── ORDER_ITEMS
│   ├── PRODUCTS
│   ├── CLICKSTREAM_EVENTS (JSON VARIANT)
│   ├── PRODUCT_REVIEWS    (JSON VARIANT)
│   └── API_LOGS           (JSON VARIANT)
│
└── DBT_JAGBADOGBE        (dbt - transformations)
    ├── stg_customers     (staging - nettoyage)
    ├── stg_orders
    ├── stg_order_items
    ├── stg_products
    ├── stg_clickstream
    ├── stg_reviews
    ├── dim_customers     (marts - dimensions)
    ├── dim_products
    ├── fct_sales         (marts - faits)
    └── fct_reviews
*/

-- ==========================================
-- 1. RBAC - HIÉRARCHIE DE RÔLES (5 points)
-- ==========================================

USE ROLE ACCOUNTADMIN;

-- Créer les rôles fonctionnels
CREATE ROLE IF NOT EXISTS ANALYST;
CREATE ROLE IF NOT EXISTS DATA_SCIENTIST;
CREATE ROLE IF NOT EXISTS DATA_ENGINEER;
CREATE ROLE IF NOT EXISTS FASHIONHUB_ADMIN;

-- Créer rôles régionaux pour Row Access Policies
CREATE ROLE IF NOT EXISTS ANALYST_EMEA;
CREATE ROLE IF NOT EXISTS ANALYST_AFRICA;
CREATE ROLE IF NOT EXISTS ANALYST_AMERICAS;

-- Hiérarchie : ANALYST < DATA_SCIENTIST < DATA_ENGINEER < FASHIONHUB_ADMIN
GRANT ROLE ANALYST TO ROLE DATA_SCIENTIST;
GRANT ROLE DATA_SCIENTIST TO ROLE DATA_ENGINEER;
GRANT ROLE DATA_ENGINEER TO ROLE FASHIONHUB_ADMIN;

-- Rôles régionaux héritent d'ANALYST
GRANT ROLE ANALYST TO ROLE ANALYST_EMEA;
GRANT ROLE ANALYST TO ROLE ANALYST_AFRICA;
GRANT ROLE ANALYST TO ROLE ANALYST_AMERICAS;

-- ==========================================
-- 1.1 PRIVILÈGES ANALYST
-- ==========================================

-- Accès base de données
GRANT USAGE ON DATABASE FASHIONHUB_DB TO ROLE ANALYST;

-- Accès schema dbt uniquement (pas RAW_DATA)
GRANT USAGE ON SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE ANALYST;

-- Accès en lecture sur tables marts uniquement (dim_*, fct_*, report_*)
GRANT SELECT ON ALL TABLES IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE ANALYST;
GRANT SELECT ON ALL VIEWS IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE ANALYST;

-- Future tables (après dbt run)
GRANT SELECT ON FUTURE TABLES IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE ANALYST;
GRANT SELECT ON FUTURE VIEWS IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE ANALYST;

-- Warehouse BI (lecture uniquement)
GRANT USAGE ON WAREHOUSE WH_BI TO ROLE ANALYST;

-- ==========================================
-- 1.2 PRIVILÈGES DATA_SCIENTIST
-- ==========================================

-- Hérite automatiquement des privilèges ANALYST (hiérarchie)

-- Accès en lecture sur RAW_DATA
GRANT USAGE ON SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_SCIENTIST;
GRANT SELECT ON ALL TABLES IN SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_SCIENTIST;
GRANT SELECT ON FUTURE TABLES IN SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_SCIENTIST;

-- Création de tables temporaires dans DBT_JAGBADOGBE
GRANT CREATE TEMPORARY TABLE ON SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE DATA_SCIENTIST;

-- Warehouses analytics
GRANT USAGE ON WAREHOUSE WH_ANALYTICS TO ROLE DATA_SCIENTIST;

-- ==========================================
-- 1.3 PRIVILÈGES DATA_ENGINEER
-- ==========================================

-- Hérite automatiquement de DATA_SCIENTIST

-- Tous privilèges sur RAW_DATA (lecture + écriture)
GRANT ALL ON SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_ENGINEER;
GRANT ALL ON ALL TABLES IN SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_ENGINEER;
GRANT ALL ON FUTURE TABLES IN SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_ENGINEER;

-- Tous privilèges sur DBT_JAGBADOGBE (lecture + écriture)
GRANT ALL ON SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE DATA_ENGINEER;
GRANT ALL ON ALL TABLES IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE DATA_ENGINEER;
GRANT ALL ON FUTURE TABLES IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO ROLE DATA_ENGINEER;

-- OPERATE sur tous les Snowpipes
GRANT OPERATE ON ALL PIPES IN SCHEMA FASHIONHUB_DB.RAW_DATA TO ROLE DATA_ENGINEER;

-- Tous les warehouses
GRANT USAGE ON WAREHOUSE WH_INGESTION TO ROLE DATA_ENGINEER;
GRANT USAGE ON WAREHOUSE WH_TRANSFORMATION TO ROLE DATA_ENGINEER;

-- ==========================================
-- 1.4 PRIVILÈGES FASHIONHUB_ADMIN
-- ==========================================

-- Tous privilèges sur la base de données
GRANT ALL ON DATABASE FASHIONHUB_DB TO ROLE FASHIONHUB_ADMIN;

-- Tous privilèges sur tous les warehouses
GRANT ALL ON WAREHOUSE WH_INGESTION TO ROLE FASHIONHUB_ADMIN;
GRANT ALL ON WAREHOUSE WH_TRANSFORMATION TO ROLE FASHIONHUB_ADMIN;
GRANT ALL ON WAREHOUSE WH_ANALYTICS TO ROLE FASHIONHUB_ADMIN;
GRANT ALL ON WAREHOUSE WH_BI TO ROLE FASHIONHUB_ADMIN;

-- ==========================================
-- 2. MASKING POLICIES (5 points)
-- ==========================================

USE SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

-- Policy masquage EMAIL
CREATE OR REPLACE MASKING POLICY MASK_EMAIL AS (VAL STRING)
RETURNS STRING ->
  CASE
    -- Admin et Data Engineer : données complètes
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER') THEN VAL
    
    -- Data Scientist : masquage partiel (2 premiers caractères visibles)
    WHEN CURRENT_ROLE() = 'DATA_SCIENTIST' 
      THEN REGEXP_REPLACE(VAL, '^(.{2}).*(@.*)$', '\\1***\\2')
    
    -- Analyst : masquage total
    ELSE '***@***.***'
  END;

-- Policy masquage TÉLÉPHONE
CREATE OR REPLACE MASKING POLICY MASK_PHONE AS (VAL STRING)
RETURNS STRING ->
  CASE
    -- Admin et Data Engineer : données complètes
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER') THEN VAL
    
    -- Data Scientist : 4 derniers chiffres visibles
    WHEN CURRENT_ROLE() = 'DATA_SCIENTIST' THEN CONCAT('****', RIGHT(VAL, 4))
    
    -- Analyst : masquage total
    ELSE '****'
  END;

-- Policy masquage MONTANTS (pour fct_sales)
CREATE OR REPLACE MASKING POLICY MASK_AMOUNT AS (VAL FLOAT)
RETURNS FLOAT ->
  CASE
    -- Admin, Data Engineer, Data Scientist : montants visibles
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER', 'DATA_SCIENTIST') THEN VAL
    
    -- Analyst : masquage
    ELSE NULL
  END;

-- ==========================================
-- 2.1 APPLICATION DES MASKING POLICIES
-- ==========================================

/*
IMPORTANT : Ces commandes doivent être exécutées APRÈS 'dbt run'
car les tables dim_customers et fct_sales n'existent pas encore.

PROCÉDURE :
1. Exécuter 'dbt run' pour créer les tables
2. Exécuter les commandes ci-dessous
3. Tester avec différents rôles
*/

-- À exécuter APRÈS dbt run :
/*
USE SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

ALTER TABLE dim_customers MODIFY COLUMN email 
  SET MASKING POLICY MASK_EMAIL;

ALTER TABLE dim_customers MODIFY COLUMN phone 
  SET MASKING POLICY MASK_PHONE;

ALTER TABLE fct_sales MODIFY COLUMN total_price 
  SET MASKING POLICY MASK_AMOUNT;

ALTER TABLE fct_sales MODIFY COLUMN gross_profit 
  SET MASKING POLICY MASK_AMOUNT;
*/

-- ==========================================
-- 2.2 TESTS MASKING POLICIES
-- ==========================================

/*
-- Test ANALYST (masquage total)
USE ROLE ANALYST;
SELECT customer_id, email, phone FROM FASHIONHUB_DB.DBT_JAGBADOGBE.dim_customers LIMIT 5;
-- Résultat attendu : email = '***@***.***', phone = '****'

-- Test DATA_SCIENTIST (masquage partiel)
USE ROLE DATA_SCIENTIST;
SELECT customer_id, email, phone FROM FASHIONHUB_DB.DBT_JAGBADOGBE.dim_customers LIMIT 5;
-- Résultat attendu : email = 'jo***@gmail.com', phone = '****5678'

-- Test FASHIONHUB_ADMIN (aucun masquage)
USE ROLE FASHIONHUB_ADMIN;
SELECT customer_id, email, phone FROM FASHIONHUB_DB.DBT_JAGBADOGBE.dim_customers LIMIT 5;
-- Résultat attendu : email = 'john.doe@gmail.com', phone = '+33612345678'
*/

-- ==========================================
-- 3. ROW ACCESS POLICIES (3 points)
-- ==========================================

USE ROLE ACCOUNTADMIN;

-- Policy accès par région géographique
CREATE OR REPLACE ROW ACCESS POLICY POLICY_REGION AS (country STRING)
RETURNS BOOLEAN ->
  CASE
    -- Admin et Data Engineer : accès global (tous les pays)
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER') THEN TRUE
    
    -- Analyst EMEA : France, Germany, UK, Spain
    WHEN CURRENT_ROLE() = 'ANALYST_EMEA' 
      AND country IN ('FR', 'DE', 'GB', 'ES') THEN TRUE
    
    -- Analyst AFRICA : Benin, Nigeria, Senegal, Morocco
    WHEN CURRENT_ROLE() = 'ANALYST_AFRICA' 
      AND country IN ('BJ', 'NG', 'SN', 'MA') THEN TRUE
    
    -- Analyst AMERICAS : USA, Canada, Brazil
    WHEN CURRENT_ROLE() = 'ANALYST_AMERICAS' 
      AND country IN ('US', 'CA', 'BR') THEN TRUE
    
    -- Par défaut : aucun accès (deny by default)
    ELSE FALSE
  END;

-- ==========================================
-- 3.1 APPLICATION ROW ACCESS POLICY
-- ==========================================

/*
IMPORTANT : À exécuter APRÈS 'dbt run'

USE SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

ALTER TABLE dim_customers 
  ADD ROW ACCESS POLICY POLICY_REGION ON (country);
*/

-- ==========================================
-- 3.2 TESTS ROW ACCESS POLICY
-- ==========================================

/*
-- Test ANALYST_AFRICA (seulement BJ, NG, SN, MA visibles)
USE ROLE ANALYST_AFRICA;
SELECT country, COUNT(*) FROM FASHIONHUB_DB.DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat attendu : 4 lignes (BJ, NG, SN, MA)

-- Test ANALYST_EMEA (seulement FR, DE, GB, ES visibles)
USE ROLE ANALYST_EMEA;
SELECT country, COUNT(*) FROM FASHIONHUB_DB.DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat attendu : 4 lignes (FR, DE, GB, ES)

-- Test FASHIONHUB_ADMIN (tous les pays visibles)
USE ROLE FASHIONHUB_ADMIN;
SELECT country, COUNT(*) FROM FASHIONHUB_DB.DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat attendu : 13 lignes (tous les pays)
*/

-- ==========================================
-- 4. DATA SHARING (4 points)
-- ==========================================

USE ROLE ACCOUNTADMIN;

-- Créer un Secure Share
CREATE SHARE IF NOT EXISTS FASHIONHUB_PUBLIC_SHARE;

-- Accorder accès à la base de données et au schéma
GRANT USAGE ON DATABASE FASHIONHUB_DB TO SHARE FASHIONHUB_PUBLIC_SHARE;
GRANT USAGE ON SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE TO SHARE FASHIONHUB_PUBLIC_SHARE;

-- ==========================================
-- 4.1 VUE SÉCURISÉE POUR LE PARTAGE
-- ==========================================

USE SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

-- Vue agrégée et anonymisée pour partage externe
CREATE OR REPLACE SECURE VIEW PUBLIC_SALES_OVERVIEW AS
SELECT 
  order_date,
  HASH(customer_id) AS customer_hash,  -- Anonymisation (impossible de retrouver customer_id)
  country,
  category,
  SUM(total_price) AS total_sales,
  SUM(gross_profit) AS total_profit,
  COUNT(DISTINCT order_id) AS nb_orders,
  AVG(total_price) AS avg_order_value
FROM fct_sales
GROUP BY 1, 2, 3, 4;

-- Partager la vue sécurisée
GRANT SELECT ON FASHIONHUB_DB.DBT_JAGBADOGBE.PUBLIC_SALES_OVERVIEW 
  TO SHARE FASHIONHUB_PUBLIC_SHARE;

-- ==========================================
-- 5. TAGS & GOUVERNANCE (3 points)
-- ==========================================

USE ROLE ACCOUNTADMIN;

-- Créer les tags de classification
CREATE TAG IF NOT EXISTS PII 
  ALLOWED_VALUES 'HIGH', 'MEDIUM', 'LOW', 'NONE';

CREATE TAG IF NOT EXISTS DATA_CLASSIFICATION 
  ALLOWED_VALUES 'PUBLIC', 'CONFIDENTIAL', 'RESTRICTED';

CREATE TAG IF NOT EXISTS DOMAIN 
  ALLOWED_VALUES 'CUSTOMER', 'PRODUCT', 'SALES', 'MARKETING', 'FINANCE', 'OPERATIONS';

-- ==========================================
-- 5.1 APPLICATION DES TAGS SUR RAW_DATA
-- ==========================================

USE SCHEMA FASHIONHUB_DB.RAW_DATA;

-- CUSTOMERS : données hautement sensibles (PII élevé)
ALTER TABLE CUSTOMERS SET TAG 
  PII = 'HIGH',
  DATA_CLASSIFICATION = 'CONFIDENTIAL',
  DOMAIN = 'CUSTOMER';

-- ORDERS : données financières modérément sensibles
ALTER TABLE ORDERS SET TAG 
  PII = 'MEDIUM',
  DATA_CLASSIFICATION = 'RESTRICTED',
  DOMAIN = 'SALES';

-- ORDER_ITEMS : données transactionnelles
ALTER TABLE ORDER_ITEMS SET TAG 
  PII = 'LOW',
  DATA_CLASSIFICATION = 'RESTRICTED',
  DOMAIN = 'SALES';

-- PRODUCTS : données publiques (pas de PII)
ALTER TABLE PRODUCTS SET TAG 
  PII = 'NONE',
  DATA_CLASSIFICATION = 'PUBLIC',
  DOMAIN = 'PRODUCT';

-- CLICKSTREAM_EVENTS : données comportementales sensibles
ALTER TABLE CLICKSTREAM_EVENTS SET TAG 
  PII = 'MEDIUM',
  DATA_CLASSIFICATION = 'CONFIDENTIAL',
  DOMAIN = 'MARKETING';

-- PRODUCT_REVIEWS : avis clients
ALTER TABLE PRODUCT_REVIEWS SET TAG 
  PII = 'LOW',
  DATA_CLASSIFICATION = 'PUBLIC',
  DOMAIN = 'PRODUCT';

-- API_LOGS : logs techniques
ALTER TABLE API_LOGS SET TAG 
  PII = 'NONE',
  DATA_CLASSIFICATION = 'CONFIDENTIAL',
  DOMAIN = 'OPERATIONS';

-- ==========================================
-- 5.3 CATALOGUE DE DONNÉES
-- ==========================================

-- Créer un schéma pour la gouvernance
CREATE SCHEMA IF NOT EXISTS FASHIONHUB_DB.GOVERNANCE;
USE SCHEMA FASHIONHUB_DB.GOVERNANCE;

-- Catalogue automatique de toutes les tables avec leurs tags
CREATE OR REPLACE VIEW DATA_CATALOG AS
SELECT
  table_schema,
  table_name,
  column_name,
  data_type,
  SYSTEM$GET_TAG('PII', table_schema || '.' || table_name, 'TABLE') AS pii_level,
  SYSTEM$GET_TAG('DATA_CLASSIFICATION', table_schema || '.' || table_name, 'TABLE') AS classification,
  SYSTEM$GET_TAG('DOMAIN', table_schema || '.' || table_name, 'TABLE') AS domain
FROM INFORMATION_SCHEMA.COLUMNS
WHERE table_schema IN ('RAW_DATA', 'DBT_JAGBADOGBE')
ORDER BY table_schema, table_name, ordinal_position;

-- Consulter le catalogue
SELECT * FROM FASHIONHUB_DB.GOVERNANCE.DATA_CATALOG
WHERE pii_level IS NOT NULL;

-- Vue agrégée pour dashboard gouvernance
CREATE OR REPLACE VIEW DATA_CATALOG_SUMMARY AS
SELECT
  table_schema,
  table_name,
  SYSTEM$GET_TAG('PII', table_schema || '.' || table_name, 'TABLE') AS pii_level,
  SYSTEM$GET_TAG('DATA_CLASSIFICATION', table_schema || '.' || table_name, 'TABLE') AS classification,
  SYSTEM$GET_TAG('DOMAIN', table_schema || '.' || table_name, 'TABLE') AS domain,
  COUNT(DISTINCT column_name) AS column_count
FROM INFORMATION_SCHEMA.COLUMNS
WHERE table_schema IN ('RAW_DATA', 'DBT_JAGBADOGBE')
GROUP BY 1, 2, 3, 4, 5
ORDER BY table_schema, table_name;

SELECT * FROM FASHIONHUB_DB.GOVERNANCE.DATA_CATALOG_SUMMARY;

-- ==========================================
-- 6. VALIDATION COMPLÈTE
-- ==========================================

/*
-- Vérifier la hiérarchie des rôles
SHOW GRANTS TO ROLE ANALYST;
SHOW GRANTS TO ROLE DATA_SCIENTIST;
SHOW GRANTS TO ROLE DATA_ENGINEER;
SHOW GRANTS TO ROLE FASHIONHUB_ADMIN;

-- Vérifier les masking policies
SHOW MASKING POLICIES IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

-- Vérifier les row access policies
SHOW ROW ACCESS POLICIES IN SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

-- Vérifier les tags
SELECT * FROM FASHIONHUB_DB.GOVERNANCE.DATA_CATALOG_SUMMARY;

-- Vérifier le data sharing
SHOW GRANTS TO SHARE FASHIONHUB_PUBLIC_SHARE;
*/

-- ==========================================
-- 7. PROCÉDURE POST-DBT RUN
-- ==========================================

/*
IMPORTANT : Après chaque 'dbt run', exécuter cette procédure pour ré-appliquer les policies

USE ROLE ACCOUNTADMIN;
USE SCHEMA FASHIONHUB_DB.DBT_JAGBADOGBE;

-- 1. Appliquer masking policies
ALTER TABLE dim_customers MODIFY COLUMN email SET MASKING POLICY MASK_EMAIL;
ALTER TABLE dim_customers MODIFY COLUMN phone SET MASKING POLICY MASK_PHONE;
ALTER TABLE fct_sales MODIFY COLUMN total_price SET MASKING POLICY MASK_AMOUNT;
ALTER TABLE fct_sales MODIFY COLUMN gross_profit SET MASKING POLICY MASK_AMOUNT;

-- 2. Appliquer row access policy
ALTER TABLE dim_customers ADD ROW ACCESS POLICY POLICY_REGION ON (country);

-- 3. Appliquer tags
ALTER TABLE dim_customers SET TAG PII = 'HIGH', DATA_CLASSIFICATION = 'CONFIDENTIAL', DOMAIN = 'CUSTOMER';
ALTER TABLE dim_products SET TAG PII = 'NONE', DATA_CLASSIFICATION = 'PUBLIC', DOMAIN = 'PRODUCT';
ALTER TABLE fct_sales SET TAG PII = 'MEDIUM', DATA_CLASSIFICATION = 'RESTRICTED', DOMAIN = 'SALES';
ALTER TABLE fct_reviews SET TAG PII = 'LOW', DATA_CLASSIFICATION = 'PUBLIC', DOMAIN = 'PRODUCT';
*/

-- ==========================================
-- FIN DU MODULE 5
-- ==========================================