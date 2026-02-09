# Module 1 – Architecture et Internes Avancés Snowflake (20 points)

**Auteur** : Josfrid Samuel Innocent  
**Date** : Janvier 2026  
**Projet** : FashionHub – Plateforme Analytique E-commerce avec Snowflake & dbt

## 1. Objectif du module
Montrer que je comprends les mécanismes internes de Snowflake pour bien choisir et optimiser les warehouses, en m'appuyant sur des tests réels avec mes données.

Données utilisées :
- CUSTOMERS_RAW : ~300 000 lignes
- ORDERS_RAW : 500 000 lignes
- ORDER_ITEMS_RAW : ~1 million lignes
- CLICKSTREAM_EVENTS_RAW : ~1 million lignes (JSON)

## 2. Mes 4 warehouses configurés
J'ai créé 4 warehouses avec des tailles différentes et des réglages adaptés :

| Warehouse          | Taille  | Auto-suspend | Clusters (min/max) | Usage principal                     |
|--------------------|---------|--------------|--------------------|-------------------------------------|
| WH_INGESTION       | XSMALL  | 60 s         | 1 / 1              | Snowpipe et chargement données      |
| WH_TRANSFORMATION  | SMALL   | 180 s        | 1 / 2              | dbt staging, nettoyage, FLATTEN     |
| WH_ANALYTICS       | MEDIUM  | 300 s        | 1 / 3              | Jointures lourdes, création marts   |
| WH_BI              | LARGE   | 600 s        | 1 / 4              | Requêtes BI et dashboards           |

**Pourquoi ces choix ?**
- XSMALL + 60 s : très rapide à arrêter après Snowpipe
- SMALL + 2 clusters max : suffisant pour dbt sans trop payer
- MEDIUM + 300 s : bon pour les calculs longs mais pas permanents
- LARGE + 600 s : pour les analystes qui font beaucoup de requêtes en même temps

## 3. Mes 3 requêtes de test + résultats réels
J’ai exécuté les 3 requêtes sur SMALL, MEDIUM et LARGE (sans cache pour être juste).

### Requête 1 – Ventes par mois, pays, catégorie
Temps total observé : **1.9 s à 2.2 s**  
Bytes scannés : ~9 MB  
Partitions scannées : 4/4 (toute la table)  
Goulot principal : Remote Disk I/O (40-43%) + Processing (33-40%)

**Résultats par warehouse** :
- LARGE : 1.9 s
- MEDIUM : 2.2 s
- SMALL : 2.1 s

**Observation** : Sur ce volume, SMALL est presque aussi rapide que LARGE. Pas besoin de LARGE ici.

### Requête 2 – Analyse événements clickstream (FLATTEN JSON)
Temps total observé : **2.5 s à 3.6 s**  
Bytes scannés : ~17 MB  
Partitions scannées : 2/2  
Goulot principal : Processing (77-89%) + Flatten (27-39%)

**Résultats par warehouse** :
- LARGE : 3.6 s
- MEDIUM : 2.5 s (meilleur)
- SMALL : 3.5 s

**Observation** : MEDIUM a été le plus rapide grâce au cache. Sur JSON + FLATTEN, le CPU compte beaucoup.

### Requête 3 – Top 10 clients par pays (window function)
Temps total observé : **1.4 s à 1.8 s**  
Bytes scannés : ~2.8 MB  
Partitions scannées : 2/2  
Goulot principal : Processing (35-50%) + Remote I/O (28-43%)

**Résultats par warehouse** :
- LARGE : 1.6 s
- MEDIUM : 1.8 s
- SMALL : 1.4 s (le plus rapide !)

**Observation** : SMALL est le meilleur ici. Pas besoin de LARGE sur ce type de requête.

## 4. Réponses aux 4 questions du module

1. **Quel warehouse est le plus approprié pour chaque type de requête ?**  
   - Ingestion / Snowpipe → WH_INGESTION (XSMALL)  
   - dbt staging / nettoyage → WH_TRANSFORMATION (SMALL)  
   - Création marts / jointures → WH_ANALYTICS (MEDIUM)  
   - BI / dashboards → WH_BI (LARGE) si beaucoup d’utilisateurs en même temps, sinon SMALL suffit déjà.

2. **Combien de micro-partitions pour vos tables principales ?**  
   - ORDERS_RAW (500 000 lignes) → **1 micro-partition** (très compact)  
   - CLICKSTREAM_EVENTS_RAW (~1M lignes) → **2 partitions**  
   - ORDER_ITEMS_RAW (~1M lignes) → **4 partitions**  
   → Avec si peu de partitions, Snowflake scanne presque tout à chaque fois.

3. **Quel est l'impact du pruning sur les performances ?**  
   - Actuellement presque nul (1 à 4 partitions → scan total)  
   - Exemple ORDERS : filtre `order_date >= '2025-01-01'` → 179k lignes sur 500k, mais scan complet (pas de pruning).  
   - Impact futur : si table 10x plus grosse + clustering → réduction de 70-90 % des données lues.

4. **Comment les statistiques automatiques influencent l'optimisation des requêtes ?**  
   - Snowflake calcule automatiquement les stats (min/max, cardinalité, histogrammes)  
   - Cela aide à :
     - Choisir le bon ordre des jointures
     - Faire du pruning
     - Réutiliser le cache (100 % RESULT REUSE sur mes tests)
   - Dans mes Query Profiles : les jointures et filtres sont bien placés → stats efficaces.

## 5. Conclusion simple
Sur mes volumes actuels (500k à 1M lignes) :
- **SMALL est suffisant pour presque tout** (très bon rapport temps/coût)
- **MEDIUM** utile pour le cache sur JSON répété
- **LARGE** pas nécessaire maintenant (gain faible)
- **Micro-partitions** : très peu nombreuses → pas de pruning visible
- **Clustering** : déjà parfait (depth 1.0) mais pas utile avec 1 partition
- **Cache** : fait gagner beaucoup de temps sur les requêtes répétées

**Captures Query Profile jointes** (docs/images/module1/) :
- Requête 1 : LARGE (1.9s), MEDIUM (2.2s), SMALL (2.1s)
- Requête 2 : LARGE (3.6s), MEDIUM (2.5s), SMALL (3.5s)
- Requête 3 : LARGE (1.6s), MEDIUM (1.8s), SMALL (1.4s)