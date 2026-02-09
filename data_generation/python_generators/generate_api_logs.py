# ============================================================
# GENERATION API_LOGS - FORMAT AVRO - PROJET FASHIONHUB
# ============================================================
# Auteur       : Josfrid Samuel Innocent
# Date         : Janvier 2026
# Projet       : FashionHub - Plateforme Analytique E-commerce
# Stack        : Snowflake + dbt
# ============================================================

import random
from datetime import datetime, timedelta
from pathlib import Path
from fastavro import writer, parse_schema  # ← Import principal

# ────────────────────────────────────────────────
# PARAMÈTRES GLOBAUX
# ────────────────────────────────────────────────
NB_LOGS = 500_000
OUTPUT_DIR = Path("data_generation/output/semi_structured/api_logs")
OUTPUT_FILE = OUTPUT_DIR / "api_logs.avro"

ERROR_4XX_5XX    = 0.08
ERROR_LARGE_BODY = 0.04

ENDPOINTS = [
    "/api/v1/products/search", "/api/v1/orders/create", "/api/v1/users/login",
    "/api/v1/cart/add", "/api/v1/reviews/submit", "/api/v1/payment/process"
]
METHODS   = ["GET", "POST", "PUT", "DELETE"]
STATUS_OK = [200, 201]
STATUS_ERR = [400, 401, 403, 404, 429, 500, 502, 503]

# ────────────────────────────────────────────────
# SCHÉMA AVRO (identique à avant, mais compatible fastavro)
# ────────────────────────────────────────────────
AVRO_SCHEMA = {
    "type": "record",
    "name": "ApiLog",
    "namespace": "fashionhub.logs",
    "fields": [
        {"name": "log_id", "type": "string"},
        {"name": "timestamp", "type": "string"},
        {"name": "endpoint", "type": "string"},
        {"name": "method", "type": "string"},
        {"name": "status_code", "type": ["int", "null"]},
        {"name": "latency_ms", "type": "int"},
        {"name": "user_id", "type": ["null", "int"]},
        {"name": "ip_address", "type": "string"},
        {"name": "request", "type": {
            "type": "record",
            "name": "Request",
            "fields": [
                {"name": "headers", "type": {
                    "type": "record",
                    "name": "Headers",
                    "fields": [
                        {"name": "User_Agent", "type": "string"},
                        {"name": "Content_Type", "type": "string"}
                    ]
                }},
                {"name": "body_size_bytes", "type": "int"}
            ]
        }},
        {"name": "response", "type": {
            "type": "record",
            "name": "Response",
            "fields": [
                {"name": "error_message", "type": "string"},
                {"name": "response_size_bytes", "type": "int"}
            ]
        }}
    ]
}

# ────────────────────────────────────────────────
# GÉNÉRATION & ÉCRITURE
# ────────────────────────────────────────────────
def generate_api_logs_avro():
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    records = []
    print("Génération des logs...")

    for i in range(1, NB_LOGS + 1):
        timestamp = datetime.now() - timedelta(seconds=random.randint(0, 31_557_600))
        status = random.choice(STATUS_ERR) if random.random() < ERROR_4XX_5XX else random.choice(STATUS_OK)

        log = {
            "log_id": f"log_{i:010d}",
            "timestamp": timestamp.isoformat(),
            "endpoint": random.choice(ENDPOINTS),
            "method": random.choice(METHODS),
            "status_code": status,
            "latency_ms": random.randint(15, 1800) if status < 400 else random.randint(800, 5000),
            "user_id": random.choice([None, random.randint(1, 300_000)]),
            "ip_address": f"185.220.{random.randint(0,255)}.{random.randint(0,255)}",
            "request": {
                "headers": {
                    "User_Agent": random.choice(["Mozilla/5.0 (iPhone)", "PostmanRuntime/7.32", "curl/8.4"]),
                    "Content_Type": "application/json"
                },
                "body_size_bytes": random.randint(200, 12000) if random.random() < ERROR_LARGE_BODY else random.randint(50, 800)
            },
            "response": {
                "error_message": "" if status < 400 else random.choice([
                    "Invalid credentials", "Rate limit exceeded", "Product not found", "Internal server error"
                ]),
                "response_size_bytes": random.randint(300, 4500)
            }
        }
        records.append(log)

        if i % 25_000 == 0:
            print(f"{i:>7,} / {NB_LOGS:,} logs générés")

    # Écriture Avro avec fastavro
    parsed_schema = parse_schema(AVRO_SCHEMA)
    with open(OUTPUT_FILE, 'wb') as out:
        writer(out, parsed_schema, records)

    print(f"\nFichier Avro généré : {OUTPUT_FILE}")
    print(f"    → {len(records):,} lignes exactement")


if __name__ == "__main__":
    generate_api_logs_avro()