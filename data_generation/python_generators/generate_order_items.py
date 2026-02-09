# ============================================================
# DATA GENERATION - ORDER ITEMS
# Projet : FASHIONHUB
# Stack  : Snowflake + dbt
#
# Objectif métier :
# - Générer le détail des lignes de commande
# - EXACTEMENT NB_ORDER_ITEMS lignes
# ============================================================

import csv
import random
from pathlib import Path

# -------------------------
# PARAMÈTRES GLOBAUX
# -------------------------

NB_ORDER_ITEMS = 1_000_000  # Nombre de lignes
NB_ORDERS = 500_000         # Référence orders.id
NB_PRODUCTS = 50_000        # Référence products.id

ERROR_QUANTITY_NEG = 0.01   # 1% de quantités négatives (anomalie)

OUTPUT_DIR = Path("data_generation/output/structured")
OUTPUT_FILE = OUTPUT_DIR / "order_items.csv"

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# -------------------------
# MAIN
# -------------------------

def main():
    """
    Génère le fichier order_items.csv.
    Chaque ligne représente un produit acheté dans une commande.
    """

    with open(OUTPUT_FILE, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)

        # En-tête normalisé
        writer.writerow(["order_id", "product_id", "quantity", "unit_price"])

        # Génération contrôlée du nombre total de lignes
        for i in range(1, NB_ORDER_ITEMS + 1):

            # Quantité commandée (avec anomalies possibles)
            quantity = random.randint(1, 5)
            if random.random() < ERROR_QUANTITY_NEG:
                quantity = -quantity

            writer.writerow([
                random.randint(1, NB_ORDERS),    # clé étrangère orders
                random.randint(1, NB_PRODUCTS),  # clé étrangère products
                quantity,
                round(random.uniform(5, 150), 2) # prix unitaire
            ])

            # Suivi d'avancement
            if i % 100_000 == 0:
                print(f"{i:,} / {NB_ORDER_ITEMS:,} order_items générés")

    print("order_items.csv généré ")

if __name__ == "__main__":
    main()
