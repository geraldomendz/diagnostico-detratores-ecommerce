"""Sorteia amostra estratificada de 200 reviews detratores (50 dev / 150 test).

Regras:
- Universo: analytics.reviews_unicos_texto WHERE elegivel_llm IS TRUE (10.854 reviews).
- Aplica src.text_prep.prepare_review_text em todo o universo para auditar a contagem
  real de PII mascarado (e-mails, documentos e telefones) e garantir que nenhum dado
  pessoal vaze no CSV público de rotulagem.
- Estratificação proporcional por (review_score, status_logistico_ref) com método dos
  maiores restos (Hamilton) e seed fixa (42) — reproduzível 100%.
- O CSV salvo omite propositalmente status_logistico_ref para manter a rotulagem
  100% cega quanto à logística (evita viés do rotulador).
"""

from __future__ import annotations

import csv
import math
import random
from collections import defaultdict
from pathlib import Path

from src.load_postgres import get_connection
from src.text_prep import prepare_review_text

ROOT_DIR = Path(__file__).resolve().parents[1]
OUTPUT_CSV = ROOT_DIR / "data" / "labels" / "amostra_rotulada_200.csv"

SEED = 42
TOTAL_SAMPLE = 200
DEV_SIZE = 50
TEST_SIZE = 150


def allocate_proportional(counts: dict[tuple, int], target: int) -> dict[tuple, int]:
    """Alocação proporcional exata via método dos maiores restos (Hamilton)."""
    total = sum(counts.values())
    if total == 0:
        raise ValueError("Universo vazio para alocação estratificada.")

    quotas = {k: (v * target) / total for k, v in counts.items()}
    alloc = {k: math.floor(q) for k, q in quotas.items()}
    remainder = target - sum(alloc.values())

    # Desempate determinístico por maior resto, depois maior estrato, depois chave
    order = sorted(
        counts.keys(),
        key=lambda k: (quotas[k] - alloc[k], counts[k], str(k)),
        reverse=True,
    )
    for k in order[:remainder]:
        alloc[k] += 1

    assert sum(alloc.values()) == target
    return alloc


def generate_sample(force: bool = False) -> None:
    if OUTPUT_CSV.exists() and not force:
        raise FileExistsError(
            f"{OUTPUT_CSV} já existe. Passe force=True apenas se quiser sobrescrever "
            "uma amostra ainda não rotulada."
        )

    query = """
        SELECT
            review_id,
            review_score,
            status_logistico_ref,
            review_comment_title,
            review_comment_message
        FROM analytics.reviews_unicos_texto
        WHERE elegivel_llm IS TRUE
        ORDER BY review_id ASC;
    """

    with get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(query)
            rows = cur.fetchall()

    # Pré-processa e mascara PII em todo o universo de 10.854 reviews
    strata: dict[tuple[int, str], list[dict]] = defaultdict(list)
    pii_totals = {"email": 0, "doc": 0, "telefone": 0, "reviews_com_pii": 0}

    for review_id, score, status_ref, title, message in rows:
        prep = prepare_review_text(title, message)
        if not prep.tem_texto_util:
            continue
        pii_totals["email"] += prep.emails_mascarados
        pii_totals["doc"] += prep.docs_mascarados
        pii_totals["telefone"] += prep.telefones_mascarados
        if prep.total_pii_mascarado > 0:
            pii_totals["reviews_com_pii"] += 1

        strata[(int(score), str(status_ref))].append(
            {
                "review_id": review_id,
                "review_score": int(score),
                "status_logistico_ref": str(status_ref),
                "texto_mascarado": prep.texto_mascarado,
            }
        )

    universe_counts = {k: len(v) for k, v in strata.items()}
    total_universe = sum(universe_counts.values())

    sample_alloc = allocate_proportional(universe_counts, TOTAL_SAMPLE)
    dev_alloc = allocate_proportional(sample_alloc, DEV_SIZE)

    rng = random.Random(SEED)
    selected: list[dict] = []

    print(f"Universo elegível auditado: {total_universe:,} reviews únicos")
    print(
        f"PII mascarado no universo completo: {pii_totals['reviews_com_pii']:,} reviews "
        f"(e-mails={pii_totals['email']}, docs={pii_totals['doc']}, "
        f"telefones={pii_totals['telefone']})\n"
    )
    print(f"{'Nota':<6} {'Status Logístico':<28} {'Univ':>7} {'Total':>6} {'Dev':>5} {'Test':>5}")
    print("-" * 62)

    for key in sorted(strata.keys()):
        score, status_ref = key
        pool = list(strata[key])
        rng.shuffle(pool)
        n_total = sample_alloc[key]
        n_dev = dev_alloc[key]
        n_test = n_total - n_dev

        chosen = pool[:n_total]
        for idx, item in enumerate(chosen):
            item["split"] = "dev" if idx < n_dev else "test"
            selected.append(item)

        print(f"{score:<6} {status_ref:<28} {len(pool):>7,} {n_total:>6} {n_dev:>5} {n_test:>5}")

    # Embaralha a ordem de apresentação para evitar viés de sequência na rotulagem
    rng.shuffle(selected)

    OUTPUT_CSV.parent.mkdir(parents=True, exist_ok=True)
    fieldnames = [
        "sample_id",
        "split",
        "review_id",
        "review_score",
        "texto_mascarado",
        "tema_principal",
        "tema_secundario",
        "cita_atraso",
        "sentimento",
        "observacao",
    ]
    with OUTPUT_CSV.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        for sample_id, item in enumerate(selected, start=1):
            writer.writerow(
                {
                    "sample_id": sample_id,
                    "split": item["split"],
                    "review_id": item["review_id"],
                    "review_score": item["review_score"],
                    "texto_mascarado": item["texto_mascarado"],
                    "tema_principal": "",
                    "tema_secundario": "",
                    "cita_atraso": "",
                    "sentimento": "",
                    "observacao": "",
                }
            )

    dev_cnt = sum(1 for x in selected if x["split"] == "dev")
    test_cnt = sum(1 for x in selected if x["split"] == "test")
    print("-" * 62)
    print(f"Amostra salva em: {OUTPUT_CSV} (total={len(selected)}, dev={dev_cnt}, test={test_cnt})")


if __name__ == "__main__":
    generate_sample()
