# ============================================================
# DATA GENERATION - CLICKSTREAM (NDJSON) - PROJET FASHIONHUB
# ============================================================

import json
import random
from datetime import datetime, timedelta
from pathlib import Path

# -------------------------
# PARAMÈTRES
# -------------------------
NB_EVENTS = 1_000_000
OUTPUT_DIR = Path("data_generation/output/semi_structured")
OUTPUT_FILE = OUTPUT_DIR / "clickstream.json"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# -------------------------
# RÉFÉRENTIELS
# -------------------------
EVENTS = ["page_view", "product_view", "add_to_cart", "purchase", "search"]
DEVICES = ["mobile", "desktop", "tablet"]
OS = ["iOS", "Android", "Windows", "macOS"]
BROWSERS = ["Chrome", "Safari", "Firefox"]

# VARIATIONS DE PAYS (à utiliser pour simuler des données "sales" mélangées)
COUNTRY_VARIATIONS = {
    "FR": ["FR", "France", "FRANCE", "france", "Françe", "FRA", "Fr"],
    "US": ["US", "USA", "U.S.A", "United States", "united states", "America", "USA"],
    "GB": ["GB", "UK", "United Kingdom", "Great Britain", "England", "GBR", "Uk"],
    "DE": ["DE", "Germany", "Deutschland", "germany", "GERMANY", "De"],
    "ES": ["ES", "Spain", "España", "spain", "SPAIN", "Es"],
    "BJ": ["BJ", "Benin", "Bénin", "benin", "BENIN", "Ben", "Bén"],
    "NG": ["NG", "Nigeria", "nigeria", "NIGERIA", "Nig", "NGN"],
    "SN": ["SN", "Senegal", "Sénégal", "senegal", "SENEGAL", "Sen", "Séné"],
    "MA": ["MA", "Morocco", "Maroc", "morocco", "MOROCCO", "Mar", "Morroco"],
    "CA": ["CA", "Canada", "canada", "CANADA", "Can"],
    "BR": ["BR", "Brazil", "Brasil", "brazil", "BRAZIL", "Brésil"],
    "CN": ["CN", "China", "chine", "CHINA", "Chine", "Ch"],
    "JP": ["JP", "Japan", "Japon", "japan", "JAPAN", "Jap"]
}

# Pondération des pays pour la génération des événements
COUNTRY_WEIGHTS = {
    "BJ": 0.05, "NG": 0.05, "SN": 0.05, "MA": 0.05, 
    "FR": 0.15, "DE": 0.10, "GB": 0.10, "ES": 0.05,
    "US": 0.15, "CA": 0.10, "BR": 0.05, "CN": 0.05, "JP": 0.05
}

def weighted_choice(choices_dict):
    """Sélectionne un élément en respectant les probabilités définies dans COUNTRY_WEIGHTS"""
    items = list(choices_dict.items())
    total = sum(w for _, w in items)
    r = random.uniform(0, total)
    upto = 0
    for k, w in items:
        if upto + w >= r: return k
        upto += w
    return items[-1][0]

def get_country_variation(country_code):
    """Retourne une variation aléatoire pour un pays donné"""
    variations = COUNTRY_VARIATIONS.get(country_code, [country_code])
    return random.choice(variations)

def main():
    print(f"Génération de {NB_EVENTS} événements...")
    
    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
        for event_id in range(1, NB_EVENTS + 1):
            
            # ---------------------------------------------------------
            # SESSION ID (Jamais NULL)
            # ---------------------------------------------------------
            current_session_id = str(random.randint(100000, 999999))

            # ---------------------------------------------------------
            # USER ID (Seulement 5% de NULL)
            # ---------------------------------------------------------
            is_anonymous = random.choices([True, False], weights=[0.05, 0.95])[0]
            
            if is_anonymous:
                user_id = None
            else:
                user_id = random.randint(1, 300_000)

            # ---------------------------------------------------------
            # PAYS - FORMAT MÉLANGÉ
            # ---------------------------------------------------------
            country_code = weighted_choice(COUNTRY_WEIGHTS)
            
            # 20% de chance d'avoir une variation de pays (pour plus de désordre)
            if random.random() < 0.20:
                country_value = get_country_variation(country_code)
            else:
                country_value = country_code

            # Construction de l'événement - STRUCTURE COHÉRENTE AVEC LE MODÈLE SQL
            event = {
                "event_id": f"evt_{event_id}",
                "timestamp": (datetime.now() - timedelta(seconds=random.randint(0, 31_557_600))).isoformat(),
                
                "user": {
                    "id": user_id,
                    "session_id": current_session_id
                },
                
                "event_type": random.choice(EVENTS),
                
                "product": {
                    "product_id": random.randint(1, 50_000),
                    "price": round(random.uniform(10, 300), 2)
                },
                
                "device": {
                    "type": random.choice(DEVICES),
                    "os": random.choice(OS),
                    "browser": random.choice(BROWSERS)
                },
                

                "geo": {
                    "country": country_value  
                }
            }

            f.write(json.dumps(event) + "\n")

            if event_id % 100_000 == 0:
                print(f"{event_id:,} events générés")

    print("✅ clickstream.json généré avec succès.")

if __name__ == "__main__":
    main()