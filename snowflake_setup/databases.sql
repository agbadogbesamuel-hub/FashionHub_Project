-- ============================================================
-- =====================================================================
-- Fichier : databases.sql
-- DATABASE & SCHEMAS - FashionHub
-- Auteur  : Josfrid Samuel Innocent
-- Date    : 27 janvier 2026
-- Projet  : FashionHub 
-- =====================================================================

-- Utilisation du rôle admin pour la configuration
USE ROLE ACCOUNTADMIN;

CREATE or replace DATABASE FASHIONHUB_DB;
USE DATABASE FASHIONHUB_DB;

-- Créer les schémas
CREATE or replace SCHEMA RAW_DATA 
  COMMENT = 'Données brutes ingérées via Snowpipe';

CREATE or replace SCHEMA STAGING 
  COMMENT = 'Données nettoyées (dbt staging models)';

CREATE or replace SCHEMA MARTS 
  COMMENT = 'Dimensions et faits (dbt marts)';

CREATE or replace SCHEMA ANALYTICS 
  COMMENT = 'Rapports et agrégations (dbt reports)';

CREATE or replace SCHEMA GOVERNANCE 
  COMMENT = 'Catalogues, tags, et métadonnées';

-- Vérification
SHOW SCHEMAS IN DATABASE FASHIONHUB_DB;