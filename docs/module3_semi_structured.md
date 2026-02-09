# RAPPORT MODULE 3 : DONNÉES SEMI-STRUCTURÉES  
## Plateforme FashionHub Analytics – Snowflake & dbt

---

## 1. INTRODUCTION

Ce rapport présente la gestion, l’analyse et l’exploitation des **données semi-structurées** au sein de Snowflake pour la plateforme **FashionHub Analytics**.

Contrairement aux données structurées traditionnelles, organisées selon des schémas fixes, les données semi-structurées (JSON, Avro, Parquet) possèdent des structures flexibles, souvent imbriquées, nécessitant des mécanismes spécifiques de stockage et d’interrogation.

L’objectif de ce module est de démontrer la capacité de Snowflake à traiter efficacement ces données grâce à :
- l’utilisation du type **VARIANT** pour le stockage flexible,
- l’exploitation de **LATERAL FLATTEN** pour l’aplatissement des structures imbriquées,
- la création de vues facilitant l’accès aux données,
- la comparaison des formats de fichiers en termes de performance et de stockage,
- l’analyse des approches **Schema-on-Read** et **Schema-on-Write**.

Les sources de données semi-structurées traitées sont :
- **CLICKSTREAM_DATA_RAW** : événements de navigation web (JSON),
- **REVIEWS_DATA_RAW** : avis clients (JSON),
- **API_LOGS_DATA_RAW** : logs techniques d’API (Avro).

---

## 2. COMPRÉHENSION DES DONNÉES BRUTES

### 2.1 Données Clickstream (JSON)

Les événements de navigation web sont stockés dans une colonne de type **VARIANT**.  
Chaque événement est représenté par une structure JSON hiérarchique comprenant :
- des informations utilisateur (identifiant, session),
- des informations techniques (device, navigateur),
- des informations de page visitée,
- un tableau `actions[]` contenant les actions réalisées lors d’un même événement.

Cette structure permet une analyse fine du comportement utilisateur, mais nécessite un **aplatissement** des tableaux pour être exploitée analytiquement.

---

### 2.2 Données Reviews (JSON)

Les avis clients présentent une structure JSON plus simple, contenant :
- l’identifiant du produit,
- l’identifiant du client,
- la note,
- le commentaire,
- la date de publication,
- des métadonnées comme la langue ou l’achat vérifié.

Ces données sont utilisées pour mesurer la satisfaction client et la perception des produits.

---

### 2.3 Logs d’API (Avro)

Les logs d’API sont fournis au format **Avro** et automatiquement convertis en **VARIANT** par Snowflake.  
Ils contiennent des informations techniques essentielles :
- endpoint appelé,
- méthode HTTP,
- code de statut,
- temps de réponse,
- messages d’erreur éventuels.

Ces données permettent le suivi des performances et la détection d’anomalies applicatives.

---

## 3. UTILISATION DU TYPE VARIANT

### 3.1 Principe du type VARIANT

Le type **VARIANT** est central dans la gestion des données semi-structurées dans Snowflake.  
Il permet de stocker des données sans schéma prédéfini tout en conservant l’intégralité de l’information.

Principaux avantages :
- flexibilité totale sur le schéma,
- support natif des formats JSON, Avro et Parquet,
- interrogation directe des champs imbriqués,
- conversion dynamique vers les types Snowflake.

---

### 3.2 Extraction par notation pointée

La notation pointée permet d’accéder aux champs imbriqués dans les objets JSON.

Exemples :
- Champ de premier niveau : `RAW_DATA:field_name`
- Champ imbriqué : `RAW_DATA:user.user_id`
- Élément de tableau : `RAW_DATA:actions[0].action`
- Conversion de type : `RAW_DATA:user.user_id::INTEGER`

Cette méthode est efficace pour les champs scalaires, mais devient limitée pour l’analyse de tableaux complets.

---

## 4. APLATISSEMENT DES TABLEAUX AVEC LATERAL FLATTEN

### 4.1 Problématique

Dans les données clickstream, le tableau `actions[]` regroupe plusieurs actions associées à un même événement.  
Sans transformation, il est impossible d’analyser ces actions individuellement.

---

### 4.2 Principe de LATERAL FLATTEN

La fonction **LATERAL FLATTEN** permet de transformer chaque élément d’un tableau JSON en une ligne distincte.

```sql
FROM clickstream_data_raw,
LATERAL FLATTEN(input => RAW_DATA:actions) f
```


### 4.2.1 Fonctionnement de l'aplatissement (Flattening)
Le traitement des données imbriquées repose sur deux concepts clés de Snowflake :
* **FLATTEN** : Transforme les éléments d'un tableau (ARRAY) ou les paires d'un objet en lignes distinctes.
* **LATERAL** : Permet de joindre le résultat de la fonction FLATTEN avec la ligne d'origine pour conserver le contexte.
* **f.value** : Représente l'élément extrait et aplati à manipuler.

### 4.3 Application au Clickstream
L’utilisation de `LATERAL FLATTEN` est critique pour le tracking web afin d'obtenir :
* **Une ligne par action utilisateur** (clic, vue, ajout au panier).
* La conservation du **contexte complet** (ID utilisateur, session, device, timestamp).
* Une base fiable pour les analyses comportementales détaillées (entonnoirs de conversion).

---

## 5. CRÉATION DE VUES POUR LES DONNÉES SEMI-STRUCTURÉES
Des vues SQL ont été créées pour encapsuler la complexité du parsing et offrir une interface tabulaire classique.

### 5.1 Vue Clickstream aplatie (`VW_CLICKSTREAM_ACTIONS`)
* Applique systématiquement le `FLATTEN`.
* Extrait les champs depuis le type `VARIANT`.
* Fournit une interface SQL simple pour les analystes BI.

### 5.2 Vue Reviews parsée (`VW_REVIEWS_PARSED`)
Structure les avis clients (Note, Commentaire, Dates, Achat vérifié). 
*Note : Aucun aplatissement n'est requis ici car il n'y a pas de tableaux imbriqués dans cette source.*

### 5.3 Vue Logs API parsée (`VW_API_LOGS_PARSED`)
Permet l'analyse des performances techniques, le suivi des erreurs et l'observation de l'utilisation des endpoints.

---

## 6. COMPARAISON DES FORMATS DE FICHIERS

| Format | Type | Avantages | Inconvénients |
| :--- | :--- | :--- | :--- |
| **CSV** | Texte | Simple, universel. | Volumineux, pas de types natifs. |
| **JSON** | Semi-structuré | Flexibilité maximale. | Verbeux, coût de parsing élevé. |
| **Parquet** | Colonnaire | **Compression & Performance**. | Binaire, nécessite un schéma. |
| **Avro** | Binaire | Schéma embarqué, idéal streaming. | Moins adapté à l'analytique pur. |

**Classement efficacité (Stockage/Lecture) :** 1. Parquet | 2. Avro | 3. CSV | 4. JSON

---

## 7. SCHEMA-ON-READ VS SCHEMA-ON-WRITE

### Schema-on-Read (Flexible)
* Données stockées en colonne `VARIANT`.
* Parsing à l'exécution de la requête.
* **Idéal pour :** La couche RAW (Ingestion rapide).

### Schema-on-Write (Performant)
* Données structurées et typées dès l'écriture.
* Meilleures performances de lecture.
* **Idéal pour :** Les couches finales (MARTS).



**Recommandation FashionHub (Approche Hybride) :**
* **RAW** : Données brutes en `VARIANT`.
* **STAGING** : Parsing, nettoyage et typage via dbt.
* **MARTS** : Tables finales structurées et optimisées.

---

## 8. CONCLUSION
Ce module démontre la capacité de Snowflake à traiter les données semi-structurées sans compromis :
1. **Flexibilité** via le type `VARIANT`.
2. **Puissance** via `LATERAL FLATTEN`.
3. **Maintenabilité** via l'architecture en couches dbt.

L'intégration dbt permet de transformer progressivement le "chaos" des données brutes en modèles analytiques robustes, documentés et prêts pour la prise de décision.