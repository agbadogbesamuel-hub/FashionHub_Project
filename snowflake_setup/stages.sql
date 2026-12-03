-- =====================================================================
-- Fichier : snowflake_setup/stages.sql
-- Stages externes vers S3 - FashionHub
-- Auteur  : Josfrid Samuel Innocent
-- Date    : 27 janvier 2026
-- Projet  : FashionHub 
-- =====================================================================

-- 0. Création de l'intégration de stockage
CREATE OR REPLACE STORAGE INTEGRATION FASHIONHUB_S3_INTEGRATION
    TYPE                        = EXTERNAL_STAGE
    STORAGE_PROVIDER            = 'S3'
    ENABLED                     = TRUE
    STORAGE_AWS_ROLE_ARN        = 'arn:aws:iam::<AWS_ACCOUNT_ID>:role/fashionhub-snowflakedbt-access-role'
    STORAGE_ALLOWED_LOCATIONS   = ('s3://fashionhub-data-raw/');

-- Vérification de l'intégration
DESC INTEGRATION FASHIONHUB_S3_INTEGRATION;

USE DATABASE FASHIONHUB_DB;
USE SCHEMA RAW_DATA;
-- =====================================================================
-- ÉTAPE A : DÉFINITION DES FORMATS 

-- Format pour les fichiers CSV (Customers, Products, etc.)
CREATE OR REPLACE FILE FORMAT FORMAT_CSV_FashionHub 
    TYPE                            = 'CSV'
    SKIP_HEADER                     = 1
    FIELD_DELIMITER                 = ','
    FIELD_OPTIONALLY_ENCLOSED_BY    = '"'
    ERROR_ON_COLUMN_COUNT_MISMATCH  = FALSE
    COMPRESSION                     = 'NONE';

-- Format pour les fichiers JSON (Clickstream, Reviews)
CREATE OR REPLACE FILE FORMAT FORMAT_JSON_FashionHub
    TYPE = 'JSON'
    STRIP_OUTER_ARRAY = FALSE   
    IGNORE_UTF8_ERRORS = TRUE
    SKIP_BYTE_ORDER_MARK = TRUE -- Supprime les caractères invisibles en début de fichier
    COMPRESSION = 'AUTO';

-- Format spécifique pour Avro
CREATE OR REPLACE FILE FORMAT FORMAT_AVRO_FashionHub 
    TYPE        = 'AVRO'
    COMPRESSION = 'AUTO';

-- =====================================================================
-- ÉTAPE B : CRÉATION DES STAGES 

-- 1. Stage structuré
CREATE OR REPLACE STAGE STAGE_STRUCTURED_S3
    STORAGE_INTEGRATION = FASHIONHUB_S3_INTEGRATION
    URL                 = 's3://fashionhub-data-raw/structured/'
    FILE_FORMAT         = FORMAT_CSV_FashionHub;

-- 2. Stage semi-structuré
CREATE OR REPLACE STAGE STAGE_SEMI_S3
    STORAGE_INTEGRATION = FASHIONHUB_S3_INTEGRATION
    URL                 = 's3://fashionhub-data-raw/semi_structured/'
    FILE_FORMAT         = FORMAT_JSON_FashionHub;