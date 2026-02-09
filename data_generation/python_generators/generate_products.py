# ============================================================
# DATA GENERATION - PRODUCTS
# Projet : FASHIONHUB | Snowflake + dbt
#
# Objectif :
# - Générer un fichier CSV unique contenant EXACTEMENT NB_PRODUCTS lignes
# - Simuler des données produits réalistes avec anomalies contrôlées
# ============================================================

import csv
import random
from pathlib import Path

# -------------------------
# PARAMÈTRES GLOBAUX
# -------------------------

NB_PRODUCTS = 50_000 

OUTPUT_DIR = Path("data_generation/output/structured")
OUTPUT_FILE = OUTPUT_DIR / "products.csv"

# Taux d'erreurs simulées
ERROR_PRICE_NEGATIVE = 0.01   # 1% de prix négatifs
ERROR_PRICE_NULL = 0.01       # 1% de prix manquants
ERROR_CATEGORY_BAD = 0.05     # 5% de catégories invalides

# Référentiels "propres"
CATEGORIES = ["Shoes", "Clothing", "Accessories", "Bags"]
BRANDS = ["Nike", "Adidas", "Zara", "H&M", "Puma", "Uniqlo"]

# Référentiels "sales" (pour tests de cleaning)
BAD_CATEGORIES = ["shoe", "clothe", "ACCESS", ""]
BAD_BRANDS = ["Nikke", "Adiddas", "Zarra"]

# Préfixes réalistes pour le naming produit
PRODUCT_PREFIX = {
    "Shoes": ["Running", "Sneakers", "Boots"],
    "Clothing": ["T-Shirt", "Jeans", "Jacket"],
    "Accessories": ["Watch", "Belt", "Hat"],
    "Bags": ["Backpack", "Handbag", "Wallet"]
}

def main():
    """
    Génère un fichier products.csv avec EXACTEMENT NB_PRODUCTS lignes.
    """

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    with open(OUTPUT_FILE, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)

        # Noms de colonnes normalisés (snake_case / dbt-friendly)
        writer.writerow(["id", "name", "category", "brand", "price", "cost"])

        for i in range(1, NB_PRODUCTS + 1):

            # Catégorie valide ou invalide selon probabilité
            category = (
                random.choice(BAD_CATEGORIES)
                if random.random() < ERROR_CATEGORY_BAD
                else random.choice(CATEGORIES)
            )

            # Marque avec fautes simulées
            brand = (
                random.choice(BAD_BRANDS)
                if random.random() < 0.02
                else random.choice(BRANDS)
            )

            # Nom produit dépendant de la catégorie si possible
            name = (
                f"{random.choice(PRODUCT_PREFIX[category])} {brand} Model {random.randint(100,999)}"
                if category in PRODUCT_PREFIX
                else f"Product_{i}"
            )

            # Prix avec anomalies possibles
            price = round(random.uniform(10, 300), 2)
            if random.random() < ERROR_PRICE_NEGATIVE:
                price = -price
            if random.random() < ERROR_PRICE_NULL:
                price = ""

            # Coût dérivé (si prix valide)
            cost = "" if price == "" else round(abs(price) * random.uniform(0.4, 0.7), 2)

            writer.writerow([i, name, category, brand, price, cost])

            if i % 5_000 == 0:
                print(f"{i:,} / {NB_PRODUCTS:,} produits générés")

    print("products.csv généré avec succes")

if __name__ == "__main__":
    main()
