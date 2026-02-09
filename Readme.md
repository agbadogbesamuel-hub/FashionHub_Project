# 🛍️ FashionHub Analytics Platform

**Plateforme Analytique E-commerce Avancée avec Snowflake & dbt**  
**Projet Final – Data Engineering & Analytics**  
**Auteur** : Josfrid Samuel Innocent AGBADOGBE  
**Date** : Février 2026  

## Table des matières

1. [Vue d’ensemble](#vue-densemble)  
2. [Contexte & Objectifs](#contexte--objectifs)  
3. [Architecture Globale](#architecture-globale)  
4. [Structure du Repository](#structure-du-repository)  
5. [Données & Sources](#données--sources)  
6. [Pipeline d’Ingestion](#pipeline-dingestion)  
7. [Modèles dbt](#modèles-dbt)  
8. [Sécurité & Gouvernance](#sécurité--gouvernance)  
9. [Documentation & Qualité](#documentation--qualité)  
10. [Installation & Exécution](#installation--exécution)  
11. [Livrables & État d’avancement](#livrables--état-davancement)  
12. [Conclusion & Perspectives](#conclusion--perspectives)  

---

## Vue d’ensemble

FashionHub Analytics est une **plateforme analytique moderne end-to-end** construite avec :
- Snowflake (stockage, calcul, Snowpipe, VARIANT, Query Profile)
- dbt (transformations, tests, documentation, marts)
- Python (génération données réalistes + sales)
- AWS S3 (stockage fichiers sources)

**Objectif pédagogique** : démontrer la maîtrise complète des concepts Snowflake + dbt dans un contexte e-commerce réaliste.
---

## Contexte & Objectifs

FashionHub est une plateforme e-commerce internationale en forte croissance.  
L’objectif est de construire une **Data Platform analytique** permettant :
- Analyse des ventes par pays/catégorie/produit
- Compréhension du comportement client (clickstream + avis)
- Pilotage des campagnes marketing (Parquet)
- Gouvernance et sécurité des données (RBAC, masking, tags)

**Objectifs du projet final** (fidèle au document) :
- Ingestion multi-formats (CSV, JSON, Avro, XML, Parquet)
- Traitement semi-structuré (VARIANT + FLATTEN)
- Modélisation analytique (staging → marts → reporting)
- Qualité, tests, documentation dbt
- Sécurité & gouvernance (module 5)

---

## Architecture Globale

```
Python → S3 (CSV/JSON/Avro/Parquet/XML) → Snowpipe → RAW_DATA (Snowflake)
                                           ↓
                                       dbt (WH_TRANSFORMATION)
                                           ↓
                             STAGING (nettoyage, parsing)
                                           ↓
                               MARTS (dim_ & fct_)
                                           ↓
                            REPORTING (vues BI)
```

**Warehouses** :
- WH_INGESTION (XSMALL) → Snowpipe
- WH_TRANSFORMATION (SMALL) → dbt staging
- WH_ANALYTICS (MEDIUM) → dbt marts
- WH_BI (LARGE) → requêtes analytiques

---

## Structure du Repository

```
fashionhub_project/
│
├── analyses/                     # Requêtes ad-hoc
│   └── .gitkeep
│
├── macros/                       # Macros SQL réutilisables
│   └── .gitkeep
│
├── models/
│   ├── marts/                    # Couche métier
│   │   ├── dim_customers.sql
│   │   ├── dim_products.sql
│   │   ├── fct_reviews.sql
│   │   └── fct_sales.sql
│   │
│   ├── staging/                  # Couche nettoyage
│   │   ├── stg_clickstream.sql
│   │   ├── stg_customers.sql
│   │   ├── stg_order_items.sql
│   │   ├── stg_orders.sql
│   │   ├── stg_products.sql
│   │   └── stg_reviews.sql
│   │
│   ├── sources.yml               # Sources RAW_DATA
│   └── schemas.yml               # Tests qualité
│
├── seeds/                        # Référentiels statiques
│   ├── countries.csv
│   └── regions.csv
│
├── snapshots/                    # SCD Type 2 (non utilisé ici)
│   └── .gitkeep
│
├── data_generation/              # Génération données
│   ├── python_generators/
│   │   ├── generate_customers.py
│   │   ├── generate_orders.py
│   │   ├── generate_order_items.py
│   │   ├── generate_products.py
│   │   ├── generate_clickstream.py
│   │   ├── generate_reviews.py
│   │   └── generate_api_logs.py
│   └── output/  
│
├── snowflake_setup/              # Scripts Snowflake
│   ├── databases.sql
│   ├── setup_all_data.sql
│   ├── stages.sql
│   └── security.sql
│
├── docs/                         # Documentation
│   ├── module1_architecture.md
│   ├── module2_ingestion.md
│   ├── module3_semi_structured.md
│   └── module5_security.md
│
├── dbt_project.yml               # Config dbt principale
├── profiles.yml                  # Connexion Snowflake (gitignore)
├── packages.yml                  # Packages dbt (gitignore)
└── README.md                     # Ce fichier
```

---

## Données & Sources

**Volumes générés** :
- customers : 300 000 lignes
- orders : 500 000 lignes
- order_items : 1 000 000 lignes
- products : 50 000 lignes
- clickstream_events : 1 000 000 événements (JSON)
- product_reviews : 150 000 avis (JSON)
- api_logs : 500 000 logs (Avro/JSON)

**Formats** :
- CSV (structured)
- JSON (semi-structuré : clickstream, reviews)
- Avro (api_logs)
- Parquet (daily_metrics – marketing)

**Ingestion** : Snowpipe auto-ingest depuis S3.

---

## Modèles dbt Implémentés

**Staging** (nettoyage & parsing) :
- stg_customers
- stg_orders
- stg_order_items
- stg_products
- stg_clickstream
- stg_reviews
- stg_daily_metrics (Parquet)

**Marts** (modèles métiers) :
- dim_customers
- dim_products
- fct_sales
- fct_reviews

**Reporting** (vues BI) :
- report_sales_overview
- report_customer_segmentation
- report_product_performance
- report_marketing_roi (en cours)

**Seeds** :
- countries.csv (normalisation pays)
- regions.csv (mapping régions)

**Tests** : unique, not_null, relationships, accepted_values (dans schemas.yml)

---

## Sécurité & Gouvernance (Module 5)

- RBAC : ANALYST, DATA_SCIENTIST, DATA_ENGINEER, ADMIN
- Masking : email (jo***@gmail.com), téléphone (****5678)
- Row Access : par région (EMEA, AFRICA…)
- Tags : PII, DATA_CLASSIFICATION
- Sharing : vue sécurisée anonymisée (PUBLIC_SALES)

---

## Installation & Exécution

1. **Snowflake** : exécute snowflake_setup/*.sql
2. **dbt** :
   ```bash
   dbt debug
   dbt deps
   dbt seed
   dbt run --select staging
   dbt test --select staging
   dbt run --select marts
   dbt run --select reporting
   dbt docs generate && dbt docs serve
   ```

---

## Conclusion & Perspectives

Projet **complet** et **robuste** :
- Ingestion automatique multi-formats
- Transformations dbt propres et testées
- Modélisation analytique métier
- Gouvernance & sécurité
- Documentation & reporting BI

**Perspectives** :
- Orchestration Dagster / Airflow
- Dashboards Tableau / Power BI
- CI/CD GitHub Actions
- Monitoring coûts Snowflake

**Merci pour votre lecture !**  