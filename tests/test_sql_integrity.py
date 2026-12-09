"""Testes de integridade SQL da camada analytics (pytest -m integration).

Garantem ausência de fan-out, reconciliação financeira exata com a camada raw,
integridade dos 4 status logísticos, domínio das notas, normalização de categorias,
janela mensal limpa e consistência do universo elegível para a LLM.
"""

from __future__ import annotations

import pytest

from src.load_postgres import get_connection

pytestmark = pytest.mark.integration

EXPECTED_LOGISTICS_STATUSES = {
    "Entregue no prazo",
    "Entregue com atraso",
    "Não entregue / Em aberto",
    "Cancelado / Indisponível",
}


@pytest.fixture(scope="module")
def db_conn():
    with get_connection() as conn:
        yield conn


def fetch_one(conn, query: str):
    with conn.cursor() as cur:
        cur.execute(query)
        return cur.fetchone()


def fetch_all(conn, query: str):
    with conn.cursor() as cur:
        cur.execute(query)
        return cur.fetchall()


def test_fato_pedidos_grain_zero_duplicates(db_conn):
    total_raw = fetch_one(db_conn, "SELECT COUNT(*) FROM raw.orders;")[0]
    total_fato, unique_orders = fetch_one(
        db_conn,
        "SELECT COUNT(*), COUNT(DISTINCT order_id) FROM analytics.fato_pedidos;",
    )
    assert total_fato == total_raw
    assert unique_orders == total_fato


def test_fato_itens_pedidos_grain_zero_duplicates(db_conn):
    total_raw = fetch_one(db_conn, "SELECT COUNT(*) FROM raw.order_items;")[0]
    total_fato, unique_items = fetch_one(
        db_conn,
        """
        SELECT COUNT(*), COUNT(DISTINCT (order_id, order_item_id))
        FROM analytics.fato_itens_pedidos;
        """,
    )
    assert total_fato == total_raw
    assert unique_items == total_fato


def test_reviews_unicos_texto_grain_zero_duplicates(db_conn):
    raw_unique = fetch_one(
        db_conn, "SELECT COUNT(DISTINCT review_id) FROM raw.order_reviews;"
    )[0]
    total_view, unique_view = fetch_one(
        db_conn,
        "SELECT COUNT(*), COUNT(DISTINCT review_id) FROM analytics.reviews_unicos_texto;",
    )
    assert total_view == raw_unique
    assert unique_view == total_view


def test_dimensions_grain_unique_keys(db_conn):
    checks = [
        ("analytics.dim_produtos", "product_id", "raw.products"),
        ("analytics.dim_vendedores", "seller_id", "raw.sellers"),
        ("analytics.dim_clientes", "customer_id", "raw.customers"),
    ]
    for dim_table, pk_col, raw_table in checks:
        raw_cnt = fetch_one(db_conn, f"SELECT COUNT(*) FROM {raw_table};")[0]
        dim_cnt, dim_distinct = fetch_one(
            db_conn, f"SELECT COUNT(*), COUNT(DISTINCT {pk_col}) FROM {dim_table};"
        )
        assert dim_cnt == raw_cnt, f"{dim_table} divergiu de {raw_table}"
        assert dim_distinct == dim_cnt, f"PK duplicada em {dim_table}"


def test_financial_reconciliation_no_fanout(db_conn):
    raw_price, raw_freight, raw_gmv = fetch_one(
        db_conn,
        """
        SELECT
            SUM(price)::NUMERIC(14, 2),
            SUM(freight_value)::NUMERIC(14, 2),
            SUM(price + freight_value)::NUMERIC(14, 2)
        FROM raw.order_items;
        """,
    )
    fato_price, fato_freight, fato_gmv = fetch_one(
        db_conn,
        """
        SELECT
            SUM(valor_produtos)::NUMERIC(14, 2),
            SUM(valor_frete)::NUMERIC(14, 2),
            SUM(gmv_total)::NUMERIC(14, 2)
        FROM analytics.fato_pedidos;
        """,
    )
    itens_price, itens_freight, itens_gmv = fetch_one(
        db_conn,
        """
        SELECT
            SUM(price)::NUMERIC(14, 2),
            SUM(freight_value)::NUMERIC(14, 2),
            SUM(item_gmv)::NUMERIC(14, 2)
        FROM analytics.fato_itens_pedidos;
        """,
    )
    raw_paid = fetch_one(
        db_conn, "SELECT SUM(payment_value)::NUMERIC(14, 2) FROM raw.order_payments;"
    )[0]
    fato_paid = fetch_one(
        db_conn,
        "SELECT SUM(valor_pago_total)::NUMERIC(14, 2) FROM analytics.fato_pedidos;",
    )[0]

    assert fato_price == raw_price == itens_price
    assert fato_freight == raw_freight == itens_freight
    assert fato_gmv == raw_gmv == itens_gmv
    assert fato_paid == raw_paid


def test_four_logistics_statuses_cover_100_percent(db_conn):
    rows = fetch_all(
        db_conn,
        """
        SELECT status_logistico, COUNT(*)
        FROM analytics.fato_pedidos
        GROUP BY status_logistico;
        """,
    )
    statuses = {status for status, _ in rows}
    total_orders = sum(cnt for _, cnt in rows)
    expected_total = fetch_one(db_conn, "SELECT COUNT(*) FROM analytics.fato_pedidos;")[0]

    assert statuses == EXPECTED_LOGISTICS_STATUSES
    assert total_orders == expected_total

    inconsistent_delays = fetch_one(
        db_conn,
        """
        SELECT COUNT(*)
        FROM analytics.fato_pedidos
        WHERE (status_logistico = 'Entregue com atraso' AND (dias_atraso IS NULL OR dias_atraso <= 0))
           OR (status_logistico = 'Entregue no prazo' AND (dias_atraso IS NULL OR dias_atraso > 0));
        """,
    )[0]
    assert inconsistent_delays == 0


def test_review_scores_and_nps_classification_consistency(db_conn):
    out_of_range = fetch_one(
        db_conn,
        """
        SELECT COUNT(*)
        FROM analytics.fato_pedidos
        WHERE review_score IS NOT NULL AND review_score NOT BETWEEN 1 AND 5;
        """,
    )[0]
    assert out_of_range == 0

    nps_mismatch = fetch_one(
        db_conn,
        """
        SELECT COUNT(*)
        FROM analytics.fato_pedidos
        WHERE (review_score IN (1, 2) AND (classificacao_nps <> 'Detrator' OR is_detrator IS NOT TRUE))
           OR (review_score = 3 AND (classificacao_nps <> 'Passivo' OR is_passivo IS NOT TRUE))
           OR (review_score IN (4, 5) AND (classificacao_nps <> 'Promotor' OR is_promotor IS NOT TRUE))
           OR (review_score IS NULL AND (classificacao_nps <> 'Sem avaliação' OR is_detrator IS NOT NULL OR tem_avaliacao IS TRUE));
        """,
    )[0]
    assert nps_mismatch == 0


def test_categories_normalized_and_no_suffix_2(db_conn):
    null_or_suffix = fetch_one(
        db_conn,
        """
        SELECT COUNT(*)
        FROM analytics.dim_produtos
        WHERE categoria IS NULL
           OR TRIM(categoria) = ''
           OR categoria LIKE '%_2';
        """,
    )[0]
    assert null_or_suffix == 0

    itens_null_cat = fetch_one(
        db_conn,
        "SELECT COUNT(*) FROM analytics.fato_itens_pedidos WHERE categoria IS NULL;",
    )[0]
    assert itens_null_cat == 0


def test_clean_monthly_window_20_complete_months(db_conn):
    meses = [
        row[0]
        for row in fetch_all(
            db_conn,
            """
            SELECT DISTINCT ano_mes
            FROM analytics.fato_pedidos
            WHERE mes_completo IS TRUE
            ORDER BY ano_mes;
            """,
        )
    ]
    assert len(meses) == 20
    assert meses[0] == "2017-01"
    assert meses[-1] == "2018-08"


def test_llm_eligible_universe_matches_audit(db_conn):
    rows = fetch_all(
        db_conn,
        """
        SELECT review_score, COUNT(*)
        FROM analytics.reviews_unicos_texto
        WHERE elegivel_llm IS TRUE
        GROUP BY review_score
        ORDER BY review_score;
        """,
    )
    by_score = dict(rows)
    assert by_score == {1: 8717, 2: 2137}
    assert sum(by_score.values()) == 10854

    empty_eligible = fetch_one(
        db_conn,
        """
        SELECT COUNT(*)
        FROM analytics.reviews_unicos_texto
        WHERE elegivel_llm IS TRUE
          AND (texto_completo IS NULL OR texto_completo !~ '[[:alnum:]]');
        """,
    )[0]
    assert empty_eligible == 0
