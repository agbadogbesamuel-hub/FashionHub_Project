# ============================================================
# DATA GENERATION - PRODUCT REVIEWS
# Projet : FASHIONHUB
# Stack  : Snowflake + dbt
#
# Objectifs :
# - Générer des avis clients e-commerce réalistes
# - Fichier JSON lines UNIQUE
# - Volume STRICTEMENT fixe
# - Données imbriquées (metadata) pour FLATTEN / analytics
# ============================================================

import json
import random
from datetime import datetime, timedelta
from pathlib import Path

# ────────────────────────────────────────────────
# PARAMÈTRES GLOBAUX
# ────────────────────────────────────────────────

NB_REVIEWS  = 150_000   # nombre TOTAL 
OUTPUT_DIR  = Path("data_generation/output/semi_structured/reviews")
OUTPUT_FILE = OUTPUT_DIR / "product_reviews.json"

# Probabilités d’anomalies (tests de qualité dbt)
ERROR_RATING_INVALID   = 0.02   # rating hors plage 1–5
ERROR_REVIEW_TEXT_NULL = 0.03   # avis vide
ERROR_DATE_FUTURE      = 0.015  # date future
ERROR_VERIFIED_FALSE   = 0.25   # achat non vérifié

# ────────────────────────────────────────────────
# RÉFÉRENTIELS MÉTIER
# ────────────────────────────────────────────────

RATINGS = [1, 2, 3, 4, 5]

REVIEW_TEXTS_POS = [
    "Excellent produit !",
    "Très satisfait, livraison rapide.",
    "Qualité top, je recommande.",
    "Parfait pour l'hiver."
]

REVIEW_TEXTS_NEG = [
    "Déçu, tissu fragile.",
    "Taille trop petite.",
    "Arrivé endommagé.",
    "Pas conforme à la photo."
]

LANGUAGES = ["fr", "en", "es", "de"]
REGIONS   = ["EU", "NA", "AF", "AS", "SA"]
DEVICES   = ["mobile", "desktop", "tablet"]

# ────────────────────────────────────────────────
# FONCTION PRINCIPALE
# ────────────────────────────────────────────────

def generate_product_reviews():
    """
    Génère exactement NB_REVIEWS avis clients.
    Chaque ligne = 1 JSON imbriqué (NDJSON).
    """
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:

        for i in range(1, NB_REVIEWS + 1):

            # Rating (avec anomalies possibles)
            rating = random.choice(RATINGS)
            if random.random() < ERROR_RATING_INVALID:
                rating = random.choice([0, 6, -1, None])

            # Texte d’avis
            if random.random() < ERROR_REVIEW_TEXT_NULL:
                review_text = ""
            else:
                review_text = (
                    random.choice(REVIEW_TEXTS_POS)
                    if rating and rating >= 4
                    else random.choice(REVIEW_TEXTS_NEG)
                )

            # Date de l’avis (3 dernières années)
            review_date = datetime.today() - timedelta(
                days=random.randint(0, 1095)
            )
            if random.random() < ERROR_DATE_FUTURE:
                review_date += timedelta(days=random.randint(1, 180))

            # Structure JSON imbriquée
            review = {
                "review_id": f"rev_{i:08d}",
                "product_id": random.randint(1, 50_000),
                "customer_id": random.randint(1, 300_000),
                "rating": rating,
                "review_text": review_text,
                "review_date": review_date.strftime("%Y-%m-%d"),
                "verified_purchase": random.random() > ERROR_VERIFIED_FALSE,
                "helpful_votes": random.randint(0, 35),

                # Métadonnées utiles pour analytics
                "metadata": {
                    "language": random.choice(LANGUAGES),
                    "region": random.choice(REGIONS),
                    "device": random.choice(DEVICES),
                    "app_version": f"v{random.randint(1,5)}.{random.randint(0,9)}.{random.randint(0,9)}",
                    "sentiment": (
                        "positive" if rating and rating >= 4
                        else "negative" if rating and rating <= 2
                        else "neutral"
                    )
                }
            }

            # Écriture JSON lines
            f.write(json.dumps(review, ensure_ascii=False) + "\n")

            # Progression
            if i % 10_000 == 0:
                print(f"{i:>7,} / {NB_REVIEWS:,} reviews générés")

    print(f"\n Fichier généré : {OUTPUT_FILE}")
    print(f"    → {NB_REVIEWS:,} lignes exactement")

if __name__ == "__main__":
    generate_product_reviews()
