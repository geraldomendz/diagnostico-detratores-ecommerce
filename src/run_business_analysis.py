"""Executa sql/04_business_analysis.sql e gera reports/business_analysis_report.md."""

from __future__ import annotations

from pathlib import Path

from src.load_postgres import get_connection
from src.run_data_quality import split_sql_statements, to_markdown_table

ROOT_DIR = Path(__file__).resolve().parents[1]
SQL_PATH = ROOT_DIR / "sql" / "04_business_analysis.sql"
REPORT_PATH = ROOT_DIR / "reports" / "business_analysis_report.md"

SECTION_TITLES = [
    "1. Pergunta 1A — Detratores (1–2), Passivos (3) e GMV por Status Logístico",
    "2. Pergunta 1B — Curva de Detratores por Faixa de Dias de Atraso",
    "3. Série Mensal Limpa (`2017-01` a `2018-08` — 20 Meses Completos)",
    "4. Pergunta 2A — Associação com Frete (% sobre Valor dos Produtos)",
    "5. Pergunta 2B — Associação com Prazo Estimado de Entrega (em Dias)",
    "6. Pergunta 2C — Associação com Meio de Pagamento e Parcelamento",
    "7. Pergunta 2D — Diagnóstico por Estado (UF, `n >= 100` avaliados)",
    "8. Pergunta 2E — Top 15 Categorias Críticas (`fato_itens_pedidos`, `n >= 100` pedidos)",
    "9. Pergunta 2F — Top 15 Vendedores Críticos (`fato_itens_pedidos`, `n >= 30` pedidos)",
    "10. Checagem de Viés de Resposta A — Taxa de Comentário por Status Logístico",
    "11. Checagem de Viés de Resposta B — Taxa de Comentário por Nota (1 vs. 2) e Status Logístico",
]


def run_business_analysis() -> None:
    sql_text = SQL_PATH.read_text(encoding="utf-8")
    statements = split_sql_statements(sql_text)

    md_parts = [
        "# Análises SQL de Negócio — Parte 1 (Perguntas 1, 2 e Viés de Resposta)\n",
        "Gerado automaticamente a partir de `sql/04_business_analysis.sql`.\n",
        "> **Nota metodológica:** todas as relações abaixo descrevem **associação observacional**, não causalidade. Na Parte 2 (Dia 10), serão incorporados os temas classificados via LLM validada e a Matriz de Priorização 2×2 final.\n",
    ]

    with get_connection() as conn:
        for idx, stmt in enumerate(statements):
            title = (
                SECTION_TITLES[idx]
                if idx < len(SECTION_TITLES)
                else f"Consulta {idx + 1}"
            )
            with conn.cursor() as cur:
                cur.execute(stmt)
                headers = [desc.name for desc in cur.description]
                rows = cur.fetchall()

            table_md = to_markdown_table(headers, rows)
            md_parts.append(f"## {title}\n\n{table_md}\n")
            print(f"\n=== {title} ===")
            print(table_md)

    REPORT_PATH.write_text("\n".join(md_parts), encoding="utf-8")
    print(f"\nRelatório salvo em: {REPORT_PATH}")


if __name__ == "__main__":
    run_business_analysis()
