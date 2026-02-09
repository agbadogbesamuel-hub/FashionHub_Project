# ============================================================
# GENERATION DAILY_METRICS - FORMAT PARQUET
# Projet : FASHIONHUB / Snowflake + dbt
# ============================================================

import pandas as pd
import random
from datetime import datetime, timedelta
from pathlib import Path

# Paramètres
NB_DAYS = 365  # 1 an de données
OUTPUT_DIR = Path("data_generation/output/structured/metrics")
OUTPUT_FILE = OUTPUT_DIR / "daily_metrics.parquet"

# Données de référence
COUNTRIES = ["FR", "DE", "GB", "ES", "US", "CA"]
DEVICES = ["mobile", "desktop", "tablet"]
CATEGORIES = ["Vêtements", "Chaussures", "Accessoires", "Sport"]

def generate_daily_metrics_parquet():
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    
    data = []
    start_date = datetime.now() - timedelta(days=NB_DAYS)
    
    for day_offset in range(NB_DAYS):
        current_date = start_date + timedelta(days=day_offset)
        date_str = current_date.strftime("%Y-%m-%d")
        
        # Génération par pays et catégorie
        for country in COUNTRIES:
            for category in CATEGORIES:
                for device in DEVICES:
                    # Métriques réalistes avec saisonnalité
                    base_volume = random.randint(100, 1000)
                    
                    # Effet week-end
                    if current_date.weekday() >= 5:  # Samedi/Dimanche
                        base_volume = int(base_volume * 1.3)
                    
                    # Effet saisonnier (été = +20%, hiver = +15%)
                    month = current_date.month
                    if month in [6, 7, 8]:  # Été
                        base_volume = int(base_volume * 1.2)
                    elif month in [11, 12, 1]:  # Hiver
                        base_volume = int(base_volume * 1.15)
                    
                    row = {
                        "date": date_str,
                        "country": country,
                        "category": category,
                        "device": device,
                        "pageviews": random.randint(base_volume, base_volume * 3),
                        "unique_visitors": random.randint(base_volume // 2, base_volume),
                        "orders": random.randint(base_volume // 10, base_volume // 3),
                        "revenue": round(random.uniform(base_volume * 50, base_volume * 200), 2),
                        "conversion_rate": round(random.uniform(1.0, 5.0), 2),
                        "avg_session_duration": random.randint(60, 600),
                        "bounce_rate": round(random.uniform(30.0, 70.0), 1)
                    }
                    data.append(row)
        
        if (day_offset + 1) % 50 == 0:
            print(f"Jour {day_offset + 1}/{NB_DAYS} généré...")
    
    # Création DataFrame et sauvegarde Parquet
    df = pd.DataFrame(data)
    df.to_parquet(OUTPUT_FILE, index=False, compression='snappy')
    
    print(f"\n✅ Fichier Parquet généré : {OUTPUT_FILE}")
    print(f"   → {len(df):,} lignes de données journalières")
    print(f"   → Taille: {OUTPUT_FILE.stat().st_size / 1024 / 1024:.2f} MB")
    print(f"   → Colonnes: {', '.join(df.columns)}")

if __name__ == "__main__":
    generate_daily_metrics_parquet()