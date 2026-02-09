# Module 2 – Ingestion de Données

## 1. INTRODUCTION

Ce rapport présente la conception et l'implémentation d'une infrastructure complète d'ingestion de données multi-sources pour la plateforme FashionHub Analytics. L'objectif principal est de mettre en place un pipeline automatisé, fiable et scalable permettant l'ingestion de données structurées et semi-structurées depuis Amazon S3 vers Snowflake.

L'architecture déployée s'appuie sur les mécanismes natifs de Snowflake, notamment Snowpipe, afin d'assurer une ingestion continue et quasi temps réel, tout en prenant en charge plusieurs formats de fichiers (CSV, Parquet, JSON, XML et Avro).

La solution repose sur quatre composants clés :
- la configuration de File Formats adaptés à chaque type de données
- l'utilisation de Stages externes connectés aux différents répertoires S3
- la mise en place de Pipes Snowpipe pour l'automatisation de l'ingestion
- l'exploitation de Stages internes pour la gestion des fichiers temporaires, des données transformées et des sauvegardes

Cette approche garantit une ingestion robuste, automatisée et extensible, tout en facilitant la gestion de sources de données hétérogènes.

## 2. ARCHITECTURE DU PIPELINE D'INGESTION

### 2.1 Vue d'ensemble

Le pipeline d'ingestion suit un flux logique et structuré, depuis les sources de données jusqu'au stockage final dans Snowflake :

1. **Sources de données** : fichiers déposés dans un bucket Amazon S3 
2. **File Formats** : définition des règles de parsing propres à chaque format de fichier
3. **Stages externes** : points d'accès Snowflake vers les différents répertoires S3
4. **Snowpipe** : mécanisme d'ingestion automatique déclenché par les événements S3
5. **Tables RAW** : stockage des données brutes dans le schéma STAGING
6. **Stages internes** : gestion des exports temporaires, des données transformées et des sauvegardes

### 2.2 Flux du pipeline

## 2. Diagramme du Pipeline d'Ingestion

```
┌──────────────────────────────────────────────────────────────────┐
│                    GÉNÉRATION DES DONNÉES                        │
│                                                                  │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │  data_generation/python_generators/                     │   │
│  │  ├── generate_customers.py     → customers.csv         │   │
│  │  ├── generate_orders.py        → orders.csv            │   │
│  │  ├── generate_order_items.py   → order_items.csv       │   │
│  │  ├── generate_products.py      → products.csv          │   │
│  │  ├── generate_clickstream.py   → clickstream.json      │   │
│  │  ├── generate_reviews.py       → product_reviews.json  │   │
│  │  └── generate_api_logs.py      → api_logs.json         │   │
│  └─────────────────────────────────────────────────────────┘   │
│                               │                                  │
│                               ▼                                  │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│                  UPLOAD VERS AWS S3                              │
│                                                                  │
│  aws s3 sync data_generation/output/ s3://fashionhub-data-raw/  │
│                                                                  │
│  Bucket S3 : fashionhub-data-raw/                               │
│  ├── structured/                                                │
│  │   ├── customers.csv         (300K lignes)                   │
│  │   ├── orders.csv            (500K lignes)                   │
│  │   ├── order_items.csv       (1M lignes)                     │
│  │   └── products.csv          (50K lignes)                    │
│  └── semi_structured/                                           │
│      ├── clickstream.json      (1M events)                      │
│      ├── product_reviews.json  (150K reviews)                   │
│      └── api_logs.json         (500K logs)                      │
└──────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌──────────────────────────────────────────────────────────────────┐
│              SNOWFLAKE STAGES (Bridge S3 ↔ Snowflake)           │
│                                                                  │
│  STAGE_STRUCTURED_S3                                            │
│  ├── URL: s3://fashionhub-data-raw/structured/                 │
│  ├── FILE_FORMAT: FORMAT_CSV_FashionHub                        │
│  └── STORAGE_INTEGRATION: FASHIONHUB_S3_INTEGRATION            │
│                                                                  │
│  STAGE_SEMI_S3                                                  │
│  ├── URL: s3://fashionhub-data-raw/semi_structured/            │
│  ├── FILE_FORMAT: FORMAT_JSON_FashionHub                       │
│  └── STORAGE_INTEGRATION: FASHIONHUB_S3_INTEGRATION            │
│                                                                  │
│  STAGE_INTERNAL_TEMP                                            │
│  └── FILE_FORMAT: FORMAT_CSV_FashionHub (local Snowflake)      │
└──────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌──────────────────────────────────────────────────────────────────┐
│              SNOWPIPE AUTO-INGESTION                             │
│                                                                  │
│  S3 Event Notification → SQS → Snowpipe → Table RAW_DATA       │
│                                                                  │
│  ┌────────────────────────┐    ┌──────────────────────────┐    │
│  │ PIPE_CUSTOMERS_AUTO    │ → │ RAW_DATA.CUSTOMERS       │    │
│  │ PIPE_ORDERS_AUTO       │ → │ RAW_DATA.ORDERS          │    │
│  │ PIPE_ORDER_ITEMS_AUTO  │ → │ RAW_DATA.ORDER_ITEMS     │    │
│  │ PIPE_PRODUCTS_AUTO     │ → │ RAW_DATA.PRODUCTS        │    │
│  │ PIPE_CLICKSTREAM_AUTO  │ → │ RAW_DATA.CLICKSTREAM_EVENTS │ │
│  │ PIPE_REVIEWS_AUTO      │ → │ RAW_DATA.PRODUCT_REVIEWS │    │
│  │ PIPE_API_LOGS_AUTO     │ → │ RAW_DATA.API_LOGS        │    │
│  └────────────────────────┘    └──────────────────────────┘    │
│                                                                  │
│  Latence : 2-5 minutes après upload fichier sur S3             │
│  Auto-resume : Oui                                              │
│  ON_ERROR : CONTINUE (skip fichiers corrompus)                 │
└──────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌──────────────────────────────────────────────────────────────────┐
│                  TABLES RAW_DATA (Snowflake)                     │
│                                                                  │
│  FASHIONHUB_DB.RAW_DATA                                         │
│  ├── CUSTOMERS          (300K rows)                             │
│  ├── ORDERS             (500K rows)                             │
│  ├── ORDER_ITEMS        (1M rows)                               │
│  ├── PRODUCTS           (50K rows)                              │
│  ├── CLICKSTREAM_EVENTS (1M rows, VARIANT column)              │
│  ├── PRODUCT_REVIEWS    (150K rows, VARIANT column)            │
│  └── API_LOGS           (500K rows, VARIANT column)             │
│                                                                  │
│  Toutes les tables ont une colonne loaded_at (TIMESTAMP_LTZ)   │
└──────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌──────────────────────────────────────────────────────────────────┐
│                     DBT TRANSFORMATIONS                          │
│                                                                  │
│  dbt sources → dbt staging → dbt marts → dbt reports           │
│  (Voir Module dbt pour détails)                                │
└──────────────────────────────────────────────────────────────────┘
``````

## 3. CONFIGURATION DES FILE FORMATS

### 3.1 Formats supportés

Afin de gérer l'hétérogénéité des sources de données, plusieurs File Formats ont été configurés :

- **FORMAT_CSV_PROJET** : données structurées (customers, orders, order_items, products)
- **FORMAT_PARQUET_PROJET** : fichiers Parquet optimisés pour la performance
- **FORMAT_JSON_PROJET** : données semi-structurées (clickstream, avis clients)
- **FORMAT_XML_PROJET** : données XML provenant de fournisseurs
- **FORMAT_AVRO_PROJET** : logs d'API au format Avro

### 3.2 Configuration détaillée

**FORMAT_CSV_PROJET**

Configuration pour gérer les variations standards rencontrées dans les fichiers structurés :
- Type : CSV
- Délimiteur de champ : virgule (,)
- Skip header : 1 ligne
- Encadrement optionnel : guillemets doubles
- Format de date : YYYY-MM-DD

Cette configuration garantit une conversion correcte des types de données lors de l'ingestion.

**FORMAT_JSON_PROJET**

Le format JSON est paramétré avec l'option STRIP_OUTER_ARRAY afin de faciliter le parsing des tableaux JSON, avec un stockage en type VARIANT offrant une flexibilité maximale.

**Autres formats**

Les formats Parquet, XML et Avro utilisent des configurations par défaut optimisées, permettant un parsing automatique des schémas et une ingestion efficace.

# CONFIGURATION DES STAGES, INGESTION ET VALIDATION  
## Projet FashionHub – Snowflake & dbt

---

## 4. CONFIGURATION DES STAGES EXTERNES (AMAZON S3)

### 4.1 Stratégie adoptée

Dans le cadre du projet **FashionHub**, une stratégie simple et progressive a été retenue pour la configuration des stages externes.  
Chaque type de source de données (CSV, JSON, XML) est associé à un **stage externe dédié**.

Cette approche permet :
- une séparation claire des flux d’ingestion
- une meilleure gouvernance des données
- un debugging et un monitoring facilités
- une architecture évolutive alignée avec le principe ELT (Extract – Load – Transform)

Cette stratégie est adaptée à un contexte de projet analytique orienté Snowflake + dbt.

---

### 4.2 Stages externes configurés

Les stages externes suivants ont été configurés pour accéder aux données stockées sur Amazon S3 :

| Stage | Chemin S3 | Format | Table cible |
|------|-----------|--------|-------------|
| S3_CUSTOMERS_STAGE | s3://fashionhub/customers/ | CSV | RAW.CUSTOMERS |
| S3_ORDERS_STAGE | s3://fashionhub/orders/ | CSV | RAW.ORDERS |
| S3_ORDER_ITEMS_STAGE | s3://fashionhub/order_items/ | CSV | RAW.ORDER_ITEMS |
| S3_PRODUCTS_STAGE | s3://fashionhub/products/ | CSV | RAW.PRODUCTS |
| S3_REVIEWS_STAGE | s3://fashionhub/reviews/ | JSON | RAW.REVIEWS |
| S3_CLICKSTREAM_STAGE | s3://fashionhub/clickstream/ | JSON | RAW.CLICKSTREAM_EVENTS |
| S3_SUPPLIERS_STAGE | s3://fashionhub/suppliers/ | XML | RAW.SUPPLIERS_XML |

> Le projet ne comprend pas encore de sources Parquet ou Avro.  
> L’architecture a néanmoins été conçue pour permettre leur intégration future.

---

### 4.3 Sécurité et contrôle d’accès

L’accès à Amazon S3 est assuré via une **Storage Integration Snowflake – AWS**, basée sur un rôle IAM respectant le principe du moindre privilège.

Permissions accordées :
- `s3:GetObject`
- `s3:ListBucket`

L’accès est limité strictement aux chemins S3 utilisés par le projet FashionHub.

---

### 4.4 Validation des stages

La validation des stages a été effectuée à l’aide de la commande :
LIST @<stage_name>;


## 5. INGESTION AUTOMATISÉE DES DONNÉES – SNOWPIPE

### 5.1 Principe de Snowpipe
Snowpipe est utilisé comme mécanisme central d’ingestion automatique des données. Il permet le chargement des fichiers dès leur arrivée sur S3, sans exécution manuelle de commandes `COPY`.

**Avantages :**
* **Ingestion continue** et scalable.
* **Absence de warehouse dédié** pour le chargement (ressources serverless).
* **Idempotence** (un fichier n’est chargé qu’une seule fois).
* **Architecture orientée événements**.



### 5.2 Configuration des pipes
Un pipe Snowpipe a été configuré pour chaque source principale.

**Exemple de syntaxe (Clients) :**
```sql
CREATE OR REPLACE PIPE PIPE_CUSTOMERS
AUTO_INGEST = TRUE
AS
COPY INTO RAW.CUSTOMERS
FROM @S3_CUSTOMERS_STAGE
FILE_FORMAT = FF_CUSTOMERS_CSV
ON_ERROR = 'CONTINUE';

```

**Pipes configurés :**

* `PIPE_CUSTOMERS`
* `PIPE_ORDERS`
* `PIPE_ORDER_ITEMS`
* `PIPE_PRODUCTS`
* `PIPE_REVIEWS`
* `PIPE_CLICKSTREAM`
* `PIPE_SUPPLIERS`

### 5.3 Gestion des erreurs

La clause `ON_ERROR = 'CONTINUE'` a été choisie afin de :

* Éviter le blocage du pipeline en cas de fichier erroné.
* Permettre l’ingestion partielle des données valides.
* Analyser les erreurs a posteriori.

Les erreurs sont consultables via :

* `COPY_HISTORY`
* `PIPE_USAGE_HISTORY`

### 5.4 Monitoring

Les commandes suivantes sont utilisées pour le suivi opérationnel :

* `SHOW PIPES;`
* `DESC PIPE <pipe_name>;`
* `SELECT SYSTEM$PIPE_STATUS('<pipe_name>');`
* `ALTER PIPE <pipe_name> REFRESH;`

---

## 6. STAGES INTERNES SNOWFLAKE

En complément des stages externes, des stages internes Snowflake sont utilisés pour des besoins ponctuels.

### 6.1 Usages principaux

Les stages internes servent notamment à :

* Exporter des résultats de requêtes.
* Sauvegarder des tables transformées.
* Faciliter les analyses exploratoires (Audit de modèles `stg_`, sauvegarde de `dim_customers`).

---

## 7. VALIDATION ET QUALITÉ DES DONNÉES

### 7.1 Chargement des données

Les tables **RAW** contiennent des volumes cohérents avec les fichiers sources générés :

* Plusieurs centaines de milliers de clients.
* Volumes importants de commandes et de lignes de commandes.
* Événements clickstream (JSON) et avis produits.

### 7.2 Validation de bout en bout

Un test complet du pipeline a été réalisé avec succès :

1. **Dépôt** d’un nouveau fichier sur S3.
2. **Ingestion automatique** via Snowpipe.
3. **Chargement** dans les tables RAW.
4. **Transformation** via dbt (staging puis marts).
5. **Validation** par des tests dbt de qualité des données.

---

## 8. CONCLUSION

Le pipeline d’ingestion du projet **FashionHub** repose sur une architecture robuste et évolutive, alignée avec les bonnes pratiques Snowflake et dbt.

### Points forts

* Séparation claire des couches **RAW**, **STAGING** et **MARTS**.
* Ingestion automatisée via **Snowpipe**.
* Support multi-formats : **CSV**, **JSON** et **XML**.
* Transformations contrôlées et testées avec **dbt**.
```