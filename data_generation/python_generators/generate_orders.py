# ============================================================
# DATA GENERATION - ORDERS
# Projet : FASHIONHUB
# Stack  : Snowflake + dbt
#
# Objectif métier :
# - Générer un fichier orders.csv UNIQUE
# - EXACTEMENT NB_ORDERS lignes
# - Simuler des commandes e-commerce réalistes
# - Introduire des anomalies volontaires pour tests dbt
# ============================================================

import csv
import random
from datetime import datetime, timedelta
from pathlib import Path

# -------------------------
# PARAMÈTRES GLOBAUX
# -------------------------

NB_ORDERS = 500_000        # Nombre strict de commandes à générer
NB_CUSTOMERS = 300_000     # Référence vers la table customers

OUTPUT_DIR = Path("data_generation/output/structured")
OUTPUT_FILE = OUTPUT_DIR / "orders.csv"

# Création du dossier de sortie si absent
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# -------------------------
# RÉFÉRENTIELS MÉTIER
# -------------------------

# Statuts valides attendus dans le modèle métier
STATUSES = ["CREATED", "PAID", "SHIPPED", "CANCELLED"]

# Valeurs invalides pour simuler une donnée brute non nettoyée
BAD_STATUSES = ["paid", "shipping", "Canceled", ""]

# Probabilités d'anomalies
ERROR_STATUS_BAD = 0.05    # 5% de statuts incorrects
ERROR_AMOUNT_NULL = 0.02   # 2% de montants manquants

# -------------------------
# MAIN
# -------------------------

def main():
    """
    Génère le fichier orders.csv.
    Chaque ligne représente une commande passée par un client.
    """

    with open(OUTPUT_FILE, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)

        # En-tête normalisé (snake_case, dbt-friendly)
        writer.writerow(["id", "customer_id", "order_date", "status", "amount"])

        # Génération ligne par ligne (1 ligne = 1 commande)
        for order_id in range(1, NB_ORDERS + 1):

            # Choix du statut (valide ou invalide selon probabilité)
            status = (
                random.choice(BAD_STATUSES)
                if random.random() < ERROR_STATUS_BAD
                else random.choice(STATUSES)
            )

            # Montant total de la commande
            # Peut être NULL pour simuler un problème de saisie / tracking
            amount = (
                ""
                if random.random() < ERROR_AMOUNT_NULL
                else round(random.uniform(20, 500), 2)
            )

            # Écriture de la commande
            writer.writerow([
                order_id,
                random.randint(1, NB_CUSTOMERS),  # clé étrangère customer
                (datetime.today() - timedelta(days=random.randint(0, 1095))).strftime("%Y-%m-%d"),
                status,
                amount
            ])

            # Log de progression (utile sur gros volumes)
            if order_id % 50_000 == 0:
                print(f"{order_id:,} / {NB_ORDERS:,} orders générées")

    print("orders.csv généré avec succes")

if __name__ == "__main__":
    main()
