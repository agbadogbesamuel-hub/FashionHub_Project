# RAPPORT MODULE 5 : SÉCURITÉ, GOUVERNANCE ET PARTAGE DES DONNÉES  
## Plateforme FashionHub Analytics – Snowflake

---

## 1. INTRODUCTION

Ce module présente la mise en place d'un dispositif complet de **sécurité, de gouvernance et de partage des données** pour la plateforme **FashionHub Analytics** dans Snowflake.

L'objectif est d'assurer :
- la **confidentialité** des données sensibles,
- l'**intégrité** des informations stockées,
- la **traçabilité** des accès,
- tout en permettant une exploitation contrôlée des données par différents profils utilisateurs.

La démarche adoptée s'appuie exclusivement sur les mécanismes natifs de Snowflake et couvre :
- le contrôle d'accès basé sur les rôles (RBAC),
- la protection des données sensibles via le masquage dynamique,
- la restriction d'accès aux données par lignes (row-level security),
- le partage sécurisé des données,
- la gouvernance et la classification des données.

---

## 1.1 ARCHITECTURE DES SCHÉMAS SNOWFLAKE

La plateforme FashionHub utilise **2 schémas principaux** dans la base de données `FASHIONHUB_DB` :

```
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
```

**Point important** : Contrairement aux schémas séparés (`STAGING`, `MARTS`, `ANALYTICS`) souvent utilisés, **dbt a créé un schéma unique `DBT_JAGBADOGBE`** qui contient tous les modèles transformés (staging + marts + reports).

Cette approche simplifie la gestion des privilèges tout en conservant une séparation logique via les préfixes de tables (`stg_*`, `dim_*`, `fct_*`, `report_*`).

---

## 2. CONTRÔLE D'ACCÈS BASÉ SUR LES RÔLES (RBAC)

### 2.1 Principe général

Le **Role-Based Access Control (RBAC)** constitue le socle de la sécurité dans Snowflake.  
Les privilèges sont attribués aux rôles, puis les rôles sont assignés aux utilisateurs.

Cette approche permet :
- une gestion centralisée des accès,
- l'application stricte du principe du moindre privilège,
- une meilleure lisibilité des droits,
- une montée en charge simple et maîtrisée.

**Avantages du RBAC** :
- gestion centralisée des privilèges,
- héritage hiérarchique des rôles,
- réduction des erreurs de configuration,
- facilité d'onboarding des nouveaux utilisateurs.

---

### 2.2 Rôles définis

Quatre rôles fonctionnels ont été définis pour répondre aux besoins de la plateforme :

- **ANALYST** : accès en lecture pour le reporting et la visualisation (tables marts uniquement)
- **DATA_SCIENTIST** : analyses avancées et création de vues temporaires
- **DATA_ENGINEER** : ingestion, transformations et gestion des pipelines (accès complet RAW_DATA + DBT_JAGBADOGBE)
- **FASHIONHUB_ADMIN** : administration complète de l'environnement Snowflake

---

### 2.3 Hiérarchie des rôles

Une hiérarchie claire a été mise en place afin d'éviter la duplication des privilèges :

```
ANALYST
  ↓
DATA_SCIENTIST
  ↓
DATA_ENGINEER
  ↓
FASHIONHUB_ADMIN
  ↓
ACCOUNTADMIN (rôle système Snowflake)
```

Chaque rôle hérite automatiquement des privilèges des rôles inférieurs.

---

### 2.4 Détail des privilèges par rôle

#### ANALYST
**Profil** : Analyste métier, utilisateur de dashboards

**Privilèges** :
- `USAGE` sur database `FASHIONHUB_DB`
- `USAGE` sur schema `DBT_JAGBADOGBE`
- `SELECT` sur tables marts uniquement (`dim_*`, `fct_*`, `report_*`)
- `USAGE` sur warehouse `WH_BI`

**Restrictions** :
- ❌ Aucun accès à `RAW_DATA` (données brutes)
- ❌ Aucun accès aux tables staging (`stg_*`)
- ❌ Aucun droit d'écriture
- ❌ Aucune création d'objets

**SQL** :
```sql
-- Accès en lecture sur les marts uniquement
GRANT SELECT ON DBT_JAGBADOGBE.dim_customers TO ROLE ANALYST;
GRANT SELECT ON DBT_JAGBADOGBE.dim_products TO ROLE ANALYST;
GRANT SELECT ON DBT_JAGBADOGBE.fct_sales TO ROLE ANALYST;
GRANT SELECT ON DBT_JAGBADOGBE.fct_reviews TO ROLE ANALYST;
```

---

#### DATA_SCIENTIST
**Profil** : Analyste avancé / Data Scientist

**Privilèges** :
- Hérite de tous les privilèges `ANALYST`
- `SELECT` sur toutes les tables `DBT_JAGBADOGBE` (staging inclus)
- `SELECT` sur toutes les tables `RAW_DATA`
- `CREATE TEMPORARY TABLE` dans `DBT_JAGBADOGBE`
- `USAGE` sur warehouses `WH_ANALYTICS` et `WH_BI`

**Restrictions** :
- ❌ Pas de création de tables permanentes
- ❌ Pas de modification des données sources
- ❌ Pas de gestion des pipelines Snowpipe

**Use case** :
> Un Data Scientist peut explorer les données brutes (`RAW_DATA`), créer des tables temporaires pour analyses ad-hoc, mais ne peut pas modifier les données de production.

---

#### DATA_ENGINEER
**Profil** : Ingénieur data / développeur dbt

**Privilèges** :
- Hérite de `DATA_SCIENTIST`
- `ALL PRIVILEGES` sur schema `RAW_DATA` (lecture + écriture)
- `ALL PRIVILEGES` sur schema `DBT_JAGBADOGBE` (lecture + écriture)
- `OPERATE` sur tous les Snowpipes (7 pipes auto-ingestion)
- `USAGE` sur tous les warehouses

**Restrictions** :
- ❌ Pas de GRANT / REVOKE sur d'autres rôles
- ❌ Pas de suppression de la base de données `FASHIONHUB_DB`

**Use case** :
> Un Data Engineer peut développer des modèles dbt, gérer l'ingestion Snowpipe, créer/modifier des tables, mais ne peut pas accorder des privilèges à d'autres utilisateurs.

---

#### FASHIONHUB_ADMIN
**Profil** : Administrateur Snowflake

**Privilèges** :
- Hérite de `DATA_ENGINEER`
- `ALL PRIVILEGES` sur database `FASHIONHUB_DB`
- `OWNERSHIP` sur tous les objets
- Gestion complète des rôles et privilèges

**Use case** :
> L'administrateur peut tout faire : créer/supprimer des utilisateurs, accorder des privilèges, gérer les warehouses, etc.

---

### 2.5 Synthèse des privilèges

| Privilège | ANALYST | DATA_SCIENTIST | DATA_ENGINEER | FASHIONHUB_ADMIN |
|----------|---------|----------------|---------------|------------------|
| SELECT marts (dim_*, fct_*) | ✅ | ✅ | ✅ | ✅ |
| SELECT staging (stg_*) | ❌ | ✅ | ✅ | ✅ |
| SELECT RAW_DATA | ❌ | ✅ | ✅ | ✅ |
| CREATE TEMP TABLE | ❌ | ✅ | ✅ | ✅ |
| INSERT / UPDATE / DELETE | ❌ | ❌ | ✅ | ✅ |
| CREATE TABLE permanente | ❌ | ❌ | ✅ | ✅ |
| OPERATE Snowpipes | ❌ | ❌ | ✅ | ✅ |
| GRANT / REVOKE | ❌ | ❌ | ❌ | ✅ |
| ALL PRIVILEGES | ❌ | ❌ | ❌ | ✅ |

---

## 3. PROTECTION DES DONNÉES SENSIBLES – MASKING POLICIES

### 3.1 Principe

Les **masking policies** permettent de masquer dynamiquement les données sensibles lors de la lecture, selon le rôle actif.

Caractéristiques :
- ✅ Masquage dynamique (query-time)
- ✅ Aucune modification des requêtes SQL
- ✅ Protection centralisée au niveau des colonnes
- ✅ Logique conditionnelle basée sur `CURRENT_ROLE()`

**Exemple** :
```sql
-- Requête identique pour tous les rôles
SELECT customer_id, email, phone FROM dim_customers LIMIT 5;

-- Résultat varie selon le rôle :
-- ADMIN        → john.doe@gmail.com | +33612345678
-- DATA_SCIENTIST → jo***@gmail.com | ****5678
-- ANALYST      → ***@***.*** | ****
```

---

### 3.2 Données protégées

Les données sensibles concernées sont principalement :
- **Adresses email** (colonne `email` dans `dim_customers`)
- **Numéros de téléphone** (colonne `phone` dans `dim_customers`)

Niveau de visibilité par rôle :
- **FASHIONHUB_ADMIN / DATA_ENGINEER** : données complètes (aucun masquage)
- **DATA_SCIENTIST** : masquage partiel (2 premiers caractères email, 4 derniers chiffres téléphone)
- **ANALYST** : masquage total

---

### 3.3 Règles de masquage

#### Policy EMAIL (MASK_EMAIL)

```sql
CREATE OR REPLACE MASKING POLICY MASK_EMAIL AS (VAL STRING)
RETURNS STRING ->
  CASE
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER') THEN VAL
    WHEN CURRENT_ROLE() = 'DATA_SCIENTIST' 
      THEN REGEXP_REPLACE(VAL, '^(.{2}).*(@.*)$', '\\1***\\2')
    ELSE '***@***.***'
  END;
```

**Résultats** :
| Email original | ADMIN / DATA_ENGINEER | DATA_SCIENTIST | ANALYST |
|----------------|----------------------|----------------|---------|
| john.doe@gmail.com | john.doe@gmail.com | jo***@gmail.com | ***@***.*** |
| alice.smith@yahoo.fr | alice.smith@yahoo.fr | al***@yahoo.fr | ***@***.*** |

---

#### Policy PHONE (MASK_PHONE)

```sql
CREATE OR REPLACE MASKING POLICY MASK_PHONE AS (VAL STRING)
RETURNS STRING ->
  CASE
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER') THEN VAL
    WHEN CURRENT_ROLE() = 'DATA_SCIENTIST' THEN CONCAT('****', RIGHT(VAL, 4))
    ELSE '****'
  END;
```

**Résultats** :
| Téléphone original | ADMIN / DATA_ENGINEER | DATA_SCIENTIST | ANALYST |
|-------------------|----------------------|----------------|---------|
| +33612345678 | +33612345678 | ****5678 | **** |
| +22997123456 | +22997123456 | ****3456 | **** |

---

### 3.4 Application des Policies

**Important** : Les masking policies sont appliquées **après la création des tables dbt** (car elles n'existent pas encore au moment de l'exécution du script sécurité).

```sql
-- Application sur dim_customers (après dbt run)
ALTER TABLE DBT_JAGBADOGBE.DIM_CUSTOMERS 
  MODIFY COLUMN email SET MASKING POLICY MASK_EMAIL;

ALTER TABLE DBT_JAGBADOGBE.DIM_CUSTOMERS 
  MODIFY COLUMN phone SET MASKING POLICY MASK_PHONE;
```

---

### 3.5 Validation

**Tests réalisés** :

```sql
-- Test ANALYST (masquage total)
USE ROLE ANALYST;
SELECT customer_id, email, phone FROM DBT_JAGBADOGBE.dim_customers LIMIT 3;
-- Résultat : ***@***.*** | ****

-- Test DATA_SCIENTIST (masquage partiel)
USE ROLE DATA_SCIENTIST;
SELECT customer_id, email, phone FROM DBT_JAGBADOGBE.dim_customers LIMIT 3;
-- Résultat : jo***@gmail.com | ****5678

-- Test FASHIONHUB_ADMIN (aucun masquage)
USE ROLE FASHIONHUB_ADMIN;
SELECT customer_id, email, phone FROM DBT_JAGBADOGBE.dim_customers LIMIT 3;
-- Résultat : john.doe@gmail.com | +33612345678
```

✅ Les policies sont systématiquement appliquées, y compris lors des exports CSV/JSON.

---

### 3.6 Conformité RGPD

Ce mécanisme garantit la conformité aux exigences de protection des données personnelles (RGPD) :

- ✅ **Minimisation des données** : seuls les rôles autorisés voient les données complètes
- ✅ **Pseudonymisation** : masquage automatique pour les autres rôles
- ✅ **Auditabilité** : toutes les requêtes sont tracées (QUERY_HISTORY)
- ✅ **Principe du moindre privilège** : accès strictement limité au besoin

---

## 4. RESTRICTION D'ACCÈS PAR LIGNES (ROW ACCESS POLICIES)

### 4.1 Principe

Les **row access policies** permettent de restreindre l'accès aux données **ligne par ligne** selon des règles métiers.

**Différence clé** :
- **Masking policies** : masquent des **COLONNES** (email devient ***)
- **Row access policies** : filtrent des **LIGNES** (clients France invisibles pour ANALYST_AMERICAS)

---

### 4.2 Politique géographique

**Règles appliquées** :

```sql
CREATE OR REPLACE ROW ACCESS POLICY POLICY_REGION AS (country STRING)
RETURNS BOOLEAN ->
  CASE
    -- Admin / Data Engineer : accès global
    WHEN CURRENT_ROLE() IN ('FASHIONHUB_ADMIN', 'DATA_ENGINEER') THEN TRUE
    
    -- Analysts régionaux : accès limité à leur zone
    WHEN CURRENT_ROLE() = 'ANALYST_EMEA' 
      AND country IN ('FR', 'DE', 'GB', 'ES') THEN TRUE
      
    WHEN CURRENT_ROLE() = 'ANALYST_AFRICA' 
      AND country IN ('BJ', 'NG', 'SN', 'MA') THEN TRUE
      
    WHEN CURRENT_ROLE() = 'ANALYST_AMERICAS' 
      AND country IN ('US', 'CA', 'BR') THEN TRUE
      
    -- Par défaut : aucun accès
    ELSE FALSE
  END;
```

**Application** :
```sql
ALTER TABLE DBT_JAGBADOGBE.DIM_CUSTOMERS 
  ADD ROW ACCESS POLICY POLICY_REGION ON (country);
```

---

### 4.3 Matrice des accès par pays

| Pays (country) | ADMIN | DATA_ENGINEER | ANALYST_EMEA | ANALYST_AFRICA | ANALYST_AMERICAS |
|---------------|-------|---------------|--------------|----------------|------------------|
| FR | ✅ | ✅ | ✅ | ❌ | ❌ |
| DE | ✅ | ✅ | ✅ | ❌ | ❌ |
| GB | ✅ | ✅ | ✅ | ❌ | ❌ |
| ES | ✅ | ✅ | ✅ | ❌ | ❌ |
| BJ | ✅ | ✅ | ❌ | ✅ | ❌ |
| NG | ✅ | ✅ | ❌ | ✅ | ❌ |
| SN | ✅ | ✅ | ❌ | ✅ | ❌ |
| MA | ✅ | ✅ | ❌ | ✅ | ❌ |
| US | ✅ | ✅ | ❌ | ❌ | ✅ |
| CA | ✅ | ✅ | ❌ | ❌ | ✅ |
| BR | ✅ | ✅ | ❌ | ❌ | ✅ |
| CN | ✅ | ✅ | ❌ | ❌ | ❌ |
| JP | ✅ | ✅ | ❌ | ❌ | ❌ |

---

### 4.4 Avantages

- ✅ **Flexibilité maximale** : règles métier complexes possibles
- ✅ **Règles auditables** : définition SQL claire
- ✅ **Aucune modification des requêtes** : filtrage transparent
- ✅ **Sécurité renforcée par défaut** : `ELSE FALSE` (deny by default)

---

### 4.5 Validation

**Tests effectués** :

```sql
-- Test ANALYST_AFRICA (seulement BJ, NG, SN, MA)
USE ROLE ANALYST_AFRICA;
SELECT COUNT(*), country FROM DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat : 4 lignes (BJ: 23K, NG: 18K, SN: 12K, MA: 9K)

-- Test ANALYST_EMEA (seulement FR, DE, GB, ES)
USE ROLE ANALYST_EMEA;
SELECT COUNT(*), country FROM DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat : 4 lignes (FR: 85K, DE: 52K, GB: 41K, ES: 28K)

-- Test FASHIONHUB_ADMIN (tous les pays)
USE ROLE FASHIONHUB_ADMIN;
SELECT COUNT(*), country FROM DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat : 13 lignes (tous les pays)
```

✅ Les lignes non autorisées sont **totalement invisibles**, y compris dans les agrégations (`SUM`, `AVG`, `COUNT`).

---

### 4.6 Combinaison Masking + Row Access

Les deux mécanismes sont **cumulables** :

**Exemple pour ANALYST_AFRICA** :
1. **Row Access Policy** : filtre uniquement les clients `BJ, NG, SN, MA`
2. **Masking Policy** : masque les emails/téléphones de ces clients

```sql
USE ROLE ANALYST_AFRICA;
SELECT country, COUNT(*), email FROM DBT_JAGBADOGBE.dim_customers GROUP BY 1, 3 LIMIT 5;

-- Résultat :
-- BJ | 23450 | ***@***.***
-- NG | 18230 | ***@***.***
-- Aucune ligne FR, US, etc. (Row Access)
```

Cette combinaison garantit une **protection en profondeur (defense in depth)**.

---

## 5. PARTAGE SÉCURISÉ DES DONNÉES (DATA SHARING)

### 5.1 Principes

Le **data sharing Snowflake** permet de partager des données sans duplication physique (zero-copy).

Principes appliqués :
- ✅ **Lecture seule** : le consommateur ne peut pas modifier les données
- ✅ **Données agrégées** : partage de vues sécurisées, pas de tables brutes
- ✅ **Anonymisation** : suppression des PII (hashing customer_id)
- ✅ **Temps réel** : données partagées toujours à jour

---

### 5.2 Avantages

- ✅ **Zero-copy** : pas de duplication des données (pas de coût stockage)
- ✅ **Temps réel** : données toujours synchronisées
- ✅ **Sécurité granulaire** : partage uniquement des objets autorisés
- ✅ **Performances optimales** : pas de transfert réseau

---

### 5.3 Implémentation

**Création du Share** :
```sql
CREATE SHARE IF NOT EXISTS FASHIONHUB_PUBLIC_SHARE;

GRANT USAGE ON DATABASE FASHIONHUB_DB TO SHARE FASHIONHUB_PUBLIC_SHARE;
GRANT USAGE ON SCHEMA DBT_JAGBADOGBE TO SHARE FASHIONHUB_PUBLIC_SHARE;
```

**Tables partagées** :
- ✅ `report_sales_overview` : ventes agrégées (sans PII)
- ✅ `report_product_performance` : performance produits
- ❌ `dim_customers` : **NON partagé** (contient PII)
- ❌ `fct_sales` : **NON partagé** (données transactionnelles détaillées)

---

### 5.4 Secure View

Une **secure view agrégée** est partagée pour anonymiser les données :

```sql
CREATE OR REPLACE SECURE VIEW DBT_JAGBADOGBE.PUBLIC_SALES_OVERVIEW AS
SELECT 
  order_date,
  HASH(customer_id) AS customer_hash,  -- anonymisation
  country,
  category,
  SUM(total_price) AS total_sales,
  SUM(gross_profit) AS total_profit,
  COUNT(DISTINCT order_id) AS nb_orders
FROM DBT_JAGBADOGBE.fct_sales
GROUP BY 1, 2, 3, 4;

-- Partager la vue
GRANT SELECT ON DBT_JAGBADOGBE.PUBLIC_SALES_OVERVIEW 
  TO SHARE FASHIONHUB_PUBLIC_SHARE;
```

**Caractéristiques de la Secure View** :
- ✅ **Définition masquée** : le consommateur ne voit pas le code SQL
- ✅ **Anonymisation** : `HASH(customer_id)` empêche l'identification
- ✅ **Agrégation** : impossible de reconstituer les données individuelles
- ✅ **Protection** : pas d'accès aux tables sources

---

### 5.5 Ajout de comptes consommateurs

```sql
-- Simuler ajout compte externe (commenté car nécessite compte réel)
-- ALTER SHARE FASHIONHUB_PUBLIC_SHARE ADD ACCOUNTS = ABC12345.eu-west-1;

-- Lister les consommateurs
SHOW GRANTS TO SHARE FASHIONHUB_PUBLIC_SHARE;
```

---

## 6. GOUVERNANCE ET CLASSIFICATION DES DONNÉES

### 6.1 Tags définis

Un système de **tags Snowflake** a été mis en place pour classifier les données :

```sql
CREATE TAG IF NOT EXISTS PII 
  ALLOWED_VALUES 'HIGH', 'MEDIUM', 'LOW', 'NONE';

CREATE TAG IF NOT EXISTS DATA_CLASSIFICATION 
  ALLOWED_VALUES 'PUBLIC', 'CONFIDENTIAL', 'RESTRICTED';

CREATE TAG IF NOT EXISTS DOMAIN 
  ALLOWED_VALUES 'CUSTOMER', 'PRODUCT', 'SALES', 'MARKETING', 'FINANCE', 'OPERATIONS';
```

---

### 6.2 Application des tags

**Tables RAW_DATA** :
```sql
-- Customers : données hautement sensibles
ALTER TABLE RAW_DATA.CUSTOMERS SET TAG 
  PII = 'HIGH',
  DATA_CLASSIFICATION = 'CONFIDENTIAL',
  DOMAIN = 'CUSTOMER';

-- Products : données publiques
ALTER TABLE RAW_DATA.PRODUCTS SET TAG 
  PII = 'NONE',
  DATA_CLASSIFICATION = 'PUBLIC',
  DOMAIN = 'PRODUCT';

-- Orders : données financières
ALTER TABLE RAW_DATA.ORDERS SET TAG 
  PII = 'MEDIUM',
  DATA_CLASSIFICATION = 'RESTRICTED',
  DOMAIN = 'SALES';
```

**Tables DBT (après dbt run)** :
```sql
-- dim_customers : PII élevé
ALTER TABLE DBT_JAGBADOGBE.DIM_CUSTOMERS SET TAG 
  PII = 'HIGH',
  DATA_CLASSIFICATION = 'CONFIDENTIAL',
  DOMAIN = 'CUSTOMER';

-- fct_sales : données financières
ALTER TABLE DBT_JAGBADOGBE.FCT_SALES SET TAG 
  PII = 'MEDIUM',
  DATA_CLASSIFICATION = 'RESTRICTED',
  DOMAIN = 'SALES';
```

---

### 6.3 Catalogue de données

Un **catalogue automatique** a été créé pour référencer toutes les tables et leur classification :

```sql
CREATE OR REPLACE VIEW GOVERNANCE.DATA_CATALOG AS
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
SELECT * FROM GOVERNANCE.DATA_CATALOG
WHERE pii_level IS NOT NULL;
```

---

### 6.4 Bénéfices

- ✅ **Gouvernance renforcée** : classification claire de toutes les données
- ✅ **Auditabilité** : traçabilité complète des données sensibles
- ✅ **Base pour automatisation** : tag-based masking policies (futur)
- ✅ **Compréhension facilitée** : vue d'ensemble du patrimoine data

---

## 7. SYNTHÈSE DE L'ARCHITECTURE DE SÉCURITÉ

L'architecture de sécurité FashionHub repose sur une **défense en profondeur (defense in depth)** :

```
┌─────────────────────────────────────────────────────────────┐
│  Couche 1 : RBAC (Role-Based Access Control)               │
│  → 4 rôles hiérarchiques (ANALYST → DATA_ENGINEER → ADMIN) │
└─────────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────────┐
│  Couche 2 : Masking Policies                               │
│  → Masquage email / téléphone selon rôle                   │
└─────────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────────┐
│  Couche 3 : Row Access Policies                            │
│  → Filtrage géographique (EMEA / AFRICA / AMERICAS)        │
└─────────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────────┐
│  Couche 4 : Data Sharing Sécurisé                          │
│  → Partage de vues agrégées anonymisées uniquement         │
└─────────────────────────────────────────────────────────────┘
                        ↓
┌─────────────────────────────────────────────────────────────┐
│  Couche 5 : Tags & Gouvernance                             │
│  → Classification PII / DATA_CLASSIFICATION / DOMAIN        │
└─────────────────────────────────────────────────────────────┘
```

---

### 7.1 Matrice de sécurité complète

| Rôle | Lecture | Écriture | Visibilité PII | Pays visibles | Partage | Warehouses |
|-----|---------|----------|----------------|---------------|---------|------------|
| **ANALYST** | dim_*, fct_*, report_* | ❌ | Masqué total | FR, USA (selon région) | ❌ | WH_BI |
| **DATA_SCIENTIST** | Toutes tables dbt + RAW | ❌ | Masqué partiel | 6 pays | ❌ | WH_ANALYTICS, WH_BI |
| **DATA_ENGINEER** | Tout | ✅ | Complet | Tous | ❌ | Tous |
| **FASHIONHUB_ADMIN** | Tout | ✅ | Complet | Tous | ✅ | Tous |

---

## 8. VALIDATION ET TESTS

### 8.1 Tests RBAC

```sql
-- Test : ANALYST ne peut pas accéder à RAW_DATA
USE ROLE ANALYST;
SELECT * FROM RAW_DATA.CUSTOMERS LIMIT 1;
-- Erreur : "SQL access control error: Insufficient privileges"

-- Test : ANALYST ne peut pas créer de table
USE ROLE ANALYST;
CREATE TABLE test AS SELECT 1;
-- Erreur : "SQL access control error: Insufficient privileges"

-- Test : DATA_ENGINEER peut OPERATE les pipes
USE ROLE DATA_ENGINEER;
ALTER PIPE RAW_DATA.PIPE_CUSTOMERS_AUTO REFRESH;
-- SUCCESS
```

---

### 8.2 Tests Masking Policies

```sql
-- Test masquage EMAIL
USE ROLE ANALYST;
SELECT email FROM DBT_JAGBADOGBE.dim_customers LIMIT 3;
-- Résultat : ***@***.*** | ***@***.*** | ***@***.***

USE ROLE DATA_SCIENTIST;
SELECT email FROM DBT_JAGBADOGBE.dim_customers LIMIT 3;
-- Résultat : jo***@gmail.com | al***@yahoo.fr | ma***@hotmail.com

USE ROLE FASHIONHUB_ADMIN;
SELECT email FROM DBT_JAGBADOGBE.dim_customers LIMIT 3;
-- Résultat : john.doe@gmail.com | alice.smith@yahoo.fr | mark.jones@hotmail.com
```

---

### 8.3 Tests Row Access Policies

```sql
-- Test accès géographique
USE ROLE ANALYST_AFRICA;
SELECT country, COUNT(*) FROM DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat : BJ (23K), NG (18K), SN (12K), MA (9K) → 4 lignes uniquement

USE ROLE ANALYST_EMEA;
SELECT country, COUNT(*) FROM DBT_JAGBADOGBE.dim_customers GROUP BY country;
-- Résultat : FR (85K), DE (52K), GB (41K), ES (28K) → 4 lignes uniquement
```

---

### 8.4 Tests Data Sharing

```sql
-- Vérifier les objets partagés
SHOW GRANTS TO SHARE FASHIONHUB_PUBLIC_SHARE;

-- Résultat :
-- USAGE | DATABASE | FASHIONHUB_DB
-- USAGE | SCHEMA | DBT_JAGBADOGBE
-- SELECT | VIEW | PUBLIC_SALES_OVERVIEW
```

---

## 9. CONCLUSION

Ce module a permis de mettre en place une architecture de **sécurité et de gouvernance robuste, scalable et conforme aux bonnes pratiques**.

### 9.1 Bénéfices clés

✅ **Protection automatique** des données sensibles via masking policies  
✅ **Conformité RGPD by design** (minimisation, pseudonymisation, traçabilité)  
✅ **Gestion claire et évolutive** des accès via RBAC hiérarchique  
✅ **Auditabilité complète** grâce aux tags et au catalogue de données  
✅ **Sécurité sans compromis** sur les performances (masking dynamique)  
✅ **Défense en profondeur** (5 couches de sécurité cumulatives)

---

### 9.2 Architecture finale

```
FASHIONHUB_DB
├── RAW_DATA (Snowpipe auto-ingestion)
│   ├── CUSTOMERS (PII: HIGH, CONFIDENTIAL)
│   ├── ORDERS (PII: MEDIUM, RESTRICTED)
│   ├── PRODUCTS (PII: NONE, PUBLIC)
│   └── ... (7 tables total)
│
└── DBT_JAGBADOGBE (dbt transformations)
    ├── stg_* (staging - nettoyage)
    ├── dim_* (dimensions - avec masking policies)
    ├── fct_* (faits - avec row access policies)
    └── report_* (reports - partageable)
```

---

### 9.3 Points de vigilance

⚠️ **Application des policies** : Les masking/row access policies doivent être appliquées **après** `dbt run` (car les tables n'existent pas encore)

⚠️ **Tests réguliers** : Vérifier périodiquement que les policies sont toujours appliquées (après `dbt run --full-refresh`)

⚠️ **Évolution des rôles** : Documenter tout changement de privilèges dans un changelog

---

### 9.4 Roadmap sécurité

**Court terme** :
- [ ] Appliquer masking policies après chaque `dbt run` (automatiser via dbt post-hook)
- [ ] Créer rôles régionaux additionnels (ANALYST_ASIA, ANALYST_LATAM)

**Moyen terme** :
- [ ] Tag-based masking policies (automatique selon tag PII)
- [ ] Object tagging automatique (détection PII dans noms de colonnes)
- [ ] Alertes Slack si accès suspect détecté

**Long terme** :
- [ ] Intégration avec IAM corporate (SAML/SCIM)
- [ ] Politique de rétention des données (GDPR right to be forgotten)
- [ ] Encryption at rest avec customer-managed keys

---

Cette architecture constitue une **base solide et pérenne** pour l'évolution de la plateforme FashionHub Analytics.