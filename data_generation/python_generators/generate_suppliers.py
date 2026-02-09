# ============================================================
# GENERATION SUPPLIERS - FORMAT XML
# Projet : FASHIONHUB / Snowflake + dbt
# ============================================================

import xml.etree.ElementTree as ET
from xml.dom import minidom
import random
from datetime import datetime, timedelta
from pathlib import Path

# Paramètres
NB_SUPPLIERS = 100
OUTPUT_DIR = Path("data_generation/output/semi_structured/suppliers")
OUTPUT_FILE = OUTPUT_DIR / "suppliers.xml"

# Données de référence
COUNTRIES = ["FR", "DE", "IT", "ES", "CN", "US", "GB", "TR", "IN", "BR"]
CATEGORIES = ["Textile", "Accessoires", "Chaussures", "Electronique", "Emballage"]
STATUS = ["ACTIVE", "INACTIVE", "PENDING", "SUSPENDED"]
TIERS = ["PREMIUM", "STANDARD", "BASIC"]

def generate_suppliers_xml():
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    
    # Création de la racine
    root = ET.Element("suppliers")
    root.set("generated_at", datetime.now().isoformat())
    root.set("count", str(NB_SUPPLIERS))
    
    for i in range(1, NB_SUPPLIERS + 1):
        supplier = ET.SubElement(root, "supplier")
        
        # Informations de base
        ET.SubElement(supplier, "supplier_id").text = f"SUP_{i:04d}"
        ET.SubElement(supplier, "name").text = f"Fournisseur {i}"
        ET.SubElement(supplier, "country").text = random.choice(COUNTRIES)
        ET.SubElement(supplier, "category").text = random.choice(CATEGORIES)
        ET.SubElement(supplier, "status").text = random.choice(STATUS)
        ET.SubElement(supplier, "tier").text = random.choice(TIERS)
        
        # Contact
        contact = ET.SubElement(supplier, "contact")
        ET.SubElement(contact, "email").text = f"contact@supplier{i}.com"
        ET.SubElement(contact, "phone").text = f"+33{random.randint(100000000, 999999999)}"
        
        # Performance
        performance = ET.SubElement(supplier, "performance")
        ET.SubElement(performance, "delivery_rate").text = str(round(random.uniform(85, 99.9), 1))
        ET.SubElement(performance, "quality_score").text = str(round(random.uniform(3.0, 5.0), 1))
        ET.SubElement(performance, "response_time_hours").text = str(random.randint(1, 48))
        
        # Dates
        dates = ET.SubElement(supplier, "dates")
        start_date = datetime.now() - timedelta(days=random.randint(30, 1825))
        ET.SubElement(dates, "contract_start").text = start_date.strftime("%Y-%m-%d")
        ET.SubElement(dates, "last_evaluation").text = (start_date + timedelta(days=random.randint(30, 365))).strftime("%Y-%m-%d")
        
        # Produits (liste)
        products = ET.SubElement(supplier, "products")
        for j in range(random.randint(1, 5)):
            product = ET.SubElement(products, "product")
            ET.SubElement(product, "product_id").text = f"PROD_{i}_{j}"
            ET.SubElement(product, "name").text = f"Produit {j+1}"
            ET.SubElement(product, "min_order_quantity").text = str(random.randint(10, 1000))
            ET.SubElement(product, "lead_time_days").text = str(random.randint(7, 60))
    
    # Formatage XML
    xml_str = minidom.parseString(ET.tostring(root)).toprettyxml(indent="  ")
    
    # Écriture
    with open(OUTPUT_FILE, "w", encoding="utf-8") as f:
        f.write(xml_str)
    
    print(f"✅ Fichier XML généré : {OUTPUT_FILE}")
    print(f"   → {NB_SUPPLIERS} fournisseurs créés")

if __name__ == "__main__":
    generate_suppliers_xml()