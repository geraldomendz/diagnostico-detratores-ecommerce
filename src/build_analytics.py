"""Executa sql/03_analytics_views.sql para criar/atualizar a camada analytics."""

from __future__ import annotations

from pathlib import Path

from src.load_postgres import get_connection

ROOT_DIR = Path(__file__).resolve().parents[1]
ANALYTICS_SQL_PATH = ROOT_DIR / "sql" / "03_analytics_views.sql"

VIEWS = [
    "analytics.dim_produtos",
    "analytics.dim_vendedores",
    "analytics.dim_clientes",
    "analytics.dim_calendario",
    "analytics.fato_pedidos",
    "analytics.fato_itens_pedidos",
    "analytics.reviews_unicos_texto",
]


def build_analytics() -> None:
    sql_text = ANALYTICS_SQL_PATH.read_text(encoding="utf-8")

    with get_connection() as conn:
        with conn.cursor() as cur:
            print("Executando sql/03_analytics_views.sql...")
            cur.execute(sql_text)
        conn.commit()

        print(f"\n{'View':<34} {'Linhas':>12}")
        print("-" * 48)
        with conn.cursor() as cur:
            for view_name in VIEWS:
                cur.execute(f"SELECT COUNT(*) FROM {view_name};")
                count = cur.fetchone()[0]
                print(f"{view_name:<34} {count:>12,}")

    print("\nCamada analytics criada/atualizada com sucesso!")


if __name__ == "__main__":
    build_analytics()
