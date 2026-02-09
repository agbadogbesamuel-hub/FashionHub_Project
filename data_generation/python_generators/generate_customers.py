# ============================================================
# GENERATION CUSTOMERS - PROJET FASHIONHUB / SNOWFLAKE + DBT
# Auteur: Josfrid Samuel Innocent
# Date: Janvier 2026
# ============================================================

import csv
import random
from datetime import datetime, timedelta
from pathlib import Path

# ------------------------------------------------------------
# CONFIGURATION ET PARAMÈTRES DU DATASET
# ------------------------------------------------------------
NB_CUSTOMERS      = 300_000
OUTPUT_DIR        = Path("data_generation/output/structured")
OUTPUT_FILE       = OUTPUT_DIR / "customers.csv"

# PROBABILITÉS AUGMENTÉES pour plus de désordre
ERROR_EMAIL_INVALID    = 0.07   # 7% d'emails mal formés (augmenté)
ERROR_EMAIL_DUPLICATE  = 0.05   # 5% de doublons (augmenté)
ERROR_PHONE_NULL       = 0.12   # 12% de numéros manquants (augmenté)
ERROR_PHONE_BAD_FORMAT = 0.10   # 10% de numéros sans indicatif (augmenté)
ERROR_COUNTRY_BAD      = 0.25   # 25% de pays écrits mal (DOUBLE!)
ERROR_DATE_FUTURE      = 0.025  # 2.5% de dates futures (augmenté)
ERROR_DATE_NULL        = 0.04   # 4% de dates manquantes (augmenté)
ERROR_NAME_SPECIAL     = 0.08   # 8% de noms avec caractères spéciaux
ERROR_TRAILING_SPACES  = 0.15   # 15% de données avec espaces en trop

# Listes de base pour la génération aléatoire (étendues)
FIRST_NAMES = ["Jean", "Marie", "Lucas", "Emma", "Ahmed", "Sarah", "Koffi", "Amina", "Youssef", "Anna", 
               "Mohamed", "Sophie", "Thomas", "Julie", "David", "Laura", "Michael", "Jennifer", 
               "Abdoulaye", "Fatou", "Kwame", "Nadia", "Carlos", "Isabella", "Kenji", "Mei"]
LAST_NAMES  = ["Martin", "Smith", "Garcia", "Diallo", "Traoré", "Nguyen", "Sow", "Touré", 
               "Williams", "Jones", "Brown", "Davis", "Miller", "Wilson", "Moore", "Taylor",
               "Diop", "Ndiaye", "Sarr", "Kone", "Camara", "Mendoza", "Silva", "Wang", "Chen", "Kim"]

EMAIL_DOMAINS      = ["gmail.com", "yahoo.fr", "hotmail.com", "outlook.fr", "icloud.com", 
                      "protonmail.com", "aol.com", "live.fr", "orange.fr", "free.fr"]
EMAIL_DOMAINS_TYPO = ["gmial.com", "yaho.fr", "hotmal.com", "oulook.fr", "gmal.com", 
                      "yahooo.com", "outlok.com", "gmaill.com"] # Plus de fautes

# Pondération : on définit l'importance de chaque marché
COUNTRY_WEIGHTS = {
    "BJ": 0.05, "NG": 0.05, "SN": 0.05, "MA": 0.05, 
    "FR": 0.15, "DE": 0.10, "GB": 0.10, "ES": 0.05,
    "US": 0.15, "CA": 0.10, "BR": 0.05, "CN": 0.05, "JP": 0.05
}

# PLUS DE VARIATIONS et INCONSISTANCES dans les formats téléphone
COUNTRY_PHONE_VARIATIONS = {
    "BJ": ["+229", "00229", "229", ""],
    "NG": ["+234", "00234", "234", "0"],
    "SN": ["+221", "00221", "221", ""],
    "MA": ["+212", "00212", "212", "0"],
    "FR": ["+33", "0033", "33", "0", ""],
    "DE": ["+49", "0049", "49", "0"],
    "GB": ["+44", "0044", "44", "0"],
    "US": ["+1", "001", "1", ""],
    "CA": ["+1", "001", "1", ""],
    "ES": ["+34", "0034", "34", ""],
    "BR": ["+55", "0055", "55", "0"],
    "CN": ["+86", "0086", "86", "0"],
    "JP": ["+81", "0081", "81", "0"]
}

# BEAUCOUP PLUS DE VARIATIONS DE PAYS (format TRÈS mélangé)
COUNTRY_VARIATIONS = {
    "FR": ["FR", "France", "FRANCE", "france", "Françe", "FRA", "Fr", "fr", 
           "FRANCE METROPOLITAINE", "France métropolitaine", "FR (France)", "F", "French"],
    "US": ["US", "USA", "U.S.A", "United States", "united states", "America", "AMERICA",
           "United States of America", "US of A", "USA", "U.S.", "États-Unis", "Etats-Unis", "US"],
    "GB": ["GB", "UK", "United Kingdom", "Great Britain", "England", "ENGLAND", "gb",
           "UK (United Kingdom)", "Britain", "BRITAIN", "Angleterre", "GBR", "Uk"],
    "DE": ["DE", "Germany", "Deutschland", "germany", "GERMANY", "De", "de", 
           "Allemagne", "allemagne", "GER", "Deutsch", "D"],
    "ES": ["ES", "Spain", "España", "spain", "SPAIN", "Espagne", "espagne", 
           "Es", "es", "Esp", "Espa", "E"],
    "BJ": ["BJ", "Benin", "Bénin", "benin", "BENIN", "Ben", "ben", "Bén", 
           "République du Bénin", "BEN", "Bénin République", "Bé"],
    "NG": ["NG", "Nigeria", "nigeria", "NIGERIA", "Nig", "nig", "NGN", 
           "Federal Republic of Nigeria", "Nigéria", "NIG", "N"],
    "SN": ["SN", "Senegal", "Sénégal", "senegal", "SENEGAL", "Sen", "sen", 
           "SEN", "Sénégalais", "SNG", "S"],
    "MA": ["MA", "Morocco", "Maroc", "morocco", "MOROCCO", "Mar", "mar", 
           "Morroco", "Marruecos", "MAR", "MA", "M"],
    "CA": ["CA", "Canada", "canada", "CANADA", "Can", "can", "CAN", 
           "CA (Canada)", "CANAD", "C"],
    "BR": ["BR", "Brazil", "Brasil", "brazil", "BRAZIL", "Brésil", "brésil",
           "BRZ", "Brasilien", "B"],
    "CN": ["CN", "China", "chine", "CHINA", "Chine", "CHN", "cn",
           "People's Republic of China", "Ch", "ch", "C"],
    "JP": ["JP", "Japan", "Japon", "japan", "JAPAN", "Jap", "jap",
           "JPN", "Nippon", "Nihon", "J"]
}

# Ajout de pays "inconnus" ou erronés
UNKNOWN_COUNTRIES = ["", "N/A", "NULL", "Unknown", "Inconnu", "Not specified", 
                     "XX", "ZZ", "International", "Global", "EU", "Europe", 
                     "Africa", "Asia", "Amerique", "Oceania", "World"]

# ------------------------------------------------------------
# FONCTIONS DE GÉNÉRATION (LOGIQUE MÉTIER)
# ------------------------------------------------------------

def weighted_choice(choices_dict):
    """Sélectionne un élément en respectant les probabilités définies"""
    items = list(choices_dict.items())
    total = sum(w for _, w in items)
    r = random.uniform(0, total)
    upto = 0
    for k, w in items:
        if upto + w >= r: return k
        upto += w
    return items[-1][0]

def get_country_variation(country_code):
    """Retourne une variation aléatoire pour un pays donné avec plus d'aléatoire"""
    # 5% de chance d'avoir un pays complètement inconnu
    if random.random() < 0.05:
        return random.choice(UNKNOWN_COUNTRIES)
    
    variations = COUNTRY_VARIATIONS.get(country_code, [country_code])
    
    # 30% de chance d'ajouter des espaces en trop
    country = random.choice(variations)
    if random.random() < 0.3:
        country = f"  {country}  "  # Espaces avant/après
    elif random.random() < 0.2:
        country = f"\t{country}\t"  # Tabs
    
    # 10% de chance d'ajouter des caractères bizarres
    if random.random() < 0.1:
        country = country.replace(" ", "_")
    
    return country

def generate_email(name, existing_emails):
    """Génère un email réaliste avec plus d'erreurs"""
    # 8% de chance d'avoir un nom avec caractères spéciaux
    if random.random() < ERROR_NAME_SPECIAL:
        name = name.replace(" ", "_").replace("é", "e").replace("è", "e")
    
    base = name.lower().replace(" ", ".")
    
    # Simuler un doublon
    if random.random() < ERROR_EMAIL_DUPLICATE and existing_emails:
        return random.choice(list(existing_emails))

    domain = random.choice(EMAIL_DOMAINS + EMAIL_DOMAINS_TYPO)
    
    # Différents formats d'email
    format_choice = random.random()
    if format_choice < 0.4:
        email = f"{base}{random.randint(1, 99)}@{domain}"
    elif format_choice < 0.7:
        email = f"{base}.{random.randint(1970, 2005)}@{domain}"
    else:
        email = f"{base}@{domain}"

    # Simuler une erreur de format
    if random.random() < ERROR_EMAIL_INVALID:
        error_type = random.random()
        if error_type < 0.3:
            email = email.replace("@", "")  # Pas de @
        elif error_type < 0.6:
            email = email.replace("@", "at")  # @ remplacé par "at"
        elif error_type < 0.8:
            email = f"{email} "  # Espace à la fin
        else:
            email = f" {email}"  # Espace au début
    
    # Ajouter parfois des espaces
    if random.random() < ERROR_TRAILING_SPACES:
        email = f"  {email}  "
    
    return email

def generate_phone(country_code):
    """Génère un numéro avec beaucoup plus de variations"""
    if random.random() < ERROR_PHONE_NULL:
        return ""  # Vide

    # Choix aléatoire du format de préfixe
    prefix_options = COUNTRY_PHONE_VARIATIONS.get(country_code, ["+"])
    prefix = random.choice(prefix_options)
    
    # Si format vide, on retourne juste un numéro local
    if prefix == "":
        return f"0{random.randint(10000000, 99999999)}"
    
    # Simuler un mauvais format
    if random.random() < ERROR_PHONE_BAD_FORMAT:
        # Formats incorrects variés
        error_type = random.random()
        if error_type < 0.3:
            # Pas de préfixe du tout
            return f"{random.randint(600000000, 799999999)}"
        elif error_type < 0.6:
            # Préfixe incomplet
            return f"00{random.randint(10000000, 99999999)}"
        elif error_type < 0.8:
            # Avec parenthèses mal placées
            return f"{prefix}(0){random.randint(10000000, 99999999)}"
        else:
            # Avec tirets mal placés
            digits = str(random.randint(10000000, 99999999))
            return f"{prefix}{digits[:2]}-{digits[2:4]}-{digits[4:]}"
    
    # Longueur variable selon le pays
    if country_code in ["BJ", "SN"]:
        length = 8
    elif country_code in ["FR", "DE", "GB", "ES"]:
        length = 9
    else:
        length = 10
    
    digits = ''.join(random.choices("0123456789", k=length))
    
    # Formats variés
    format_choice = random.random()
    if format_choice < 0.3:
        # Avec espaces
        if length == 10:
            return f"{prefix} {digits[:2]} {digits[2:4]} {digits[4:6]} {digits[6:]}"
        else:
            return f"{prefix} {digits[:3]} {digits[3:]}"
    elif format_choice < 0.6:
        # Avec tirets
        return f"{prefix}{digits[:2]}-{digits[2:4]}-{digits[4:]}"
    elif format_choice < 0.8:
        # Avec points
        return f"{prefix}{digits[:2]}.{digits[2:4]}.{digits[4:]}"
    else:
        # Normal
        return f"{prefix}{digits}"

def generate_date_inscription():
    """Génère des dates avec plus d'anomalies"""
    if random.random() < ERROR_DATE_NULL:
        return ""  # Vide

    today = datetime.today()
    
    # Simuler une anomalie : date dans le futur
    if random.random() < ERROR_DATE_FUTURE:
        days_future = random.randint(1, 730)  # Jusqu'à 2 ans dans le futur
        date_obj = today + timedelta(days=days_future)
    else:
        # Date normale : entre aujourd'hui et il y a ~5 ans
        max_days = 365 * 5
        days_past = random.randint(0, max_days)
        date_obj = today - timedelta(days=days_past)
    
    # FORMAT UNIQUE : toujours YYYY-MM-DD pour Snowflake
    return date_obj.strftime("%Y-%m-%d")  # ← TOUJOURS ce format

def add_trailing_spaces(value):
    """Ajoute des espaces en trop aléatoirement"""
    if random.random() < ERROR_TRAILING_SPACES:
        if random.random() < 0.5:
            return f"  {value}"  # Espaces avant
        else:
            return f"{value}  "  # Espaces après
    return value

# ------------------------------------------------------------
# EXÉCUTION DU SCRIPT (MAIN)
# ------------------------------------------------------------

def main():
    # Création du dossier de sortie
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    existing_emails = set()
    
    print("Génération de données CUSTOMERS avec désordre réaliste...")
    print(f"Nombre de clients : {NB_CUSTOMERS:,}")
    print(f"Probabilité pays mal formatés : {ERROR_COUNTRY_BAD*100}%")
    print(f"Probabilité téléphones incorrects : {ERROR_PHONE_BAD_FORMAT*100}%\n")

    with open(OUTPUT_FILE, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["id", "nom", "email", "telephone", "pays", "date_inscription"])

        for i in range(1, NB_CUSTOMERS + 1):
            # Nom avec parfois des variations
            nom = f"{random.choice(FIRST_NAMES)} {random.choice(LAST_NAMES)}"
            
            # Choix du pays
            country_code = weighted_choice(COUNTRY_WEIGHTS)
            
            # Beaucoup plus de chances d'avoir des variations de pays
            if random.random() < ERROR_COUNTRY_BAD:
                pays = get_country_variation(country_code)
            else:
                pays = country_code
            
            # Email
            email = generate_email(nom, existing_emails)
            if "@" in email and email.strip(): 
                existing_emails.add(email.strip().lower())
            
            # Téléphone
            telephone = generate_phone(country_code)
            
            # Date
            date_inscription = generate_date_inscription()
            
            # Ajouter des espaces en trop sur certaines colonnes
            if random.random() < 0.2:
                nom = add_trailing_spaces(nom)
            if random.random() < 0.15:
                email = add_trailing_spaces(email)
            if random.random() < 0.1:
                telephone = add_trailing_spaces(telephone)
            
            # Écriture
            writer.writerow([i, nom, email, telephone, pays, date_inscription])

            # Barre de progression
            if i % 25_000 == 0:
                print(f"{i:>7,} / {NB_CUSTOMERS:,} clients générés...")
                print(f"  Exemple: {nom[:20]}... | Pays: {pays[:15]}... | Tél: {telephone[:15]}...")

    print(f"\n✅ Terminé ! Fichier disponible : {OUTPUT_FILE}")
    print(f"📊 Statistiques estimées:")
    print(f"   - ~{int(NB_CUSTOMERS * ERROR_COUNTRY_BAD):,} pays mal formatés")
    print(f"   - ~{int(NB_CUSTOMERS * ERROR_EMAIL_DUPLICATE):,} emails en double")
    print(f"   - ~{int(NB_CUSTOMERS * ERROR_PHONE_NULL):,} téléphones manquants")
    print(f"   - ~{int(NB_CUSTOMERS * 0.05):,} pays 'inconnus' (N/A, NULL, etc.)")

if __name__ == "__main__":
    main()