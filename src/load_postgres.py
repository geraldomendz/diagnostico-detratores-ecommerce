"""Carga reprodutível dos 9 CSVs da Olist para a camada raw do PostgreSQL.

Usa PostgreSQL COPY FROM STDIN via psycopg para alta velocidade e fidelidade
de tipos (preservando zeros à esquerda em CEPs e campos multiline em reviews).
"""

from __future__ import annotations

import csv
import os
import sys
from pathlib import Path

import psycopg
from dotenv import load_dotenv

ROOT_DIR = Path(__file__).resolve().parents[1]
RAW_DATA_DIR = ROOT_DIR / "data" / "raw"
DDL_PATH = ROOT_DIR / "sql" / "01_create_raw.sql"

TABLE_FILES: list[tuple[str, str]] = [
    ("raw.customers", "olist_customers_dataset.csv"),
    ("raw.geolocation", "olist_geolocation_dataset.csv"),
    ("raw.orders", "olist_orders_dataset.csv"),
    ("raw.order_items", "olist_order_items_dataset.csv"),
    ("raw.order_payments", "olist_order_payments_dataset.csv"),
    ("raw.order_reviews", "olist_order_reviews_dataset.csv"),
    ("raw.products", "olist_products_dataset.csv"),
    ("raw.sellers", "olist_sellers_dataset.csv"),
    ("raw.product_category_translation", "product_category_name_translation.csv"),
]


def get_connection() -> psycopg.Connection:
    load_dotenv(ROOT_DIR / ".env")
    return psycopg.connect(
        host=os.getenv("PGHOST", "localhost"),
        port=int(os.getenv("PGPORT", "5433")),
        dbname=os.getenv("PGDATABASE", "olist_detratores"),
        user=os.getenv("PGUSER", "postgres"),
        password=os.getenv("PGPASSWORD", "postgres"),
    )


def count_csv_rows(csv_path: Path) -> int:
    """Conta registros lógicos do CSV respeitando campos com quebra de linha."""
    with csv_path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f)
        next(reader, None)  # pula cabeçalho
        return sum(1 for _ in reader)


def load_all_raw() -> None:
    missing = [fname for _, fname in TABLE_FILES if not (RAW_DATA_DIR / fname).exists()]
    if missing:
        raise FileNotFoundError(
            f"Arquivos ausentes em {RAW_DATA_DIR}: {', '.join(missing)}"
        )

    ddl_sql = DDL_PATH.read_text(encoding="utf-8")

    with get_connection() as conn:
        with conn.cursor() as cur:
            print("1/2 Criando schemas e tabelas da camada raw...")
            cur.execute(ddl_sql)
        conn.commit()

        print("2/2 Carregando os 9 arquivos CSV via COPY...")
        print(f"{'Tabela':<36} {'CSV':>10} {'Postgres':>10} {'Status':>8}")
        print("-" * 68)

        all_match = True
        for table_name, filename in TABLE_FILES:
            csv_path = RAW_DATA_DIR / filename
            expected_rows = count_csv_rows(csv_path)

            with conn.cursor() as cur:
                copy_sql = (
                    f"COPY {table_name} FROM STDIN "
                    "WITH (FORMAT csv, HEADER true, NULL '', ENCODING 'UTF8')"
                )
                with csv_path.open("rb") as f:
                    # Remove eventual BOM UTF-8 do início do arquivo
                    first_chunk = f.read(65536)
                    if first_chunk.startswith(b"\xef\xbb\xbf"):
                        first_chunk = first_chunk[3:]
                    with cur.copy(copy_sql) as copy:
                        if first_chunk:
                            copy.write(first_chunk)
                        while chunk := f.read(65536):
                            copy.write(chunk)

                cur.execute(f"SELECT COUNT(*) FROM {table_name};")
                loaded_rows = cur.fetchone()[0]
            conn.commit()

            ok = expected_rows == loaded_rows
            all_match = all_match and ok
            status = "OK" if ok else "ERRO"
            print(f"{table_name:<36} {expected_rows:>10,} {loaded_rows:>10,} {status:>8}")

    print("-" * 68)
    if not all_match:
        print("ATENÇÃO: Divergência encontrada na contagem de linhas!", file=sys.stderr)
        sys.exit(1)
    print("Carga da camada raw concluída com 100% de fidelidade!")


if __name__ == "__main__":
    load_all_raw()
