"""Executa as consultas de sql/02_data_quality.sql e gera reports/data_quality_report.md."""

from __future__ import annotations

from pathlib import Path

from src.load_postgres import get_connection

ROOT_DIR = Path(__file__).resolve().parents[1]
DQ_SQL_PATH = ROOT_DIR / "sql" / "02_data_quality.sql"
REPORT_PATH = ROOT_DIR / "reports" / "data_quality_report.md"

SECTION_TITLES = [
    "1. Volumetria Geral (Camada RAW)",
    "2. Duplicidade N:N em `order_reviews`",
    "3. Risco de Fan-out (Multi-item, Multi-categoria, Multi-vendedor e Multi-pagamento)",
    "4. Anomalias de Datas e Status",
    "5. Divergência Financeira (Pagamento vs. Itens + Frete)",
    "6. Produtos sem Categoria e Variantes `_2`",
    "7. Série Temporal Mensal (Identificação de Meses Incompletos)",
    "8. Cobertura de Texto em Reviews (`title + message`) por Nota",
]


def split_sql_statements(sql_text: str) -> list[str]:
    statements: list[str] = []
    current: list[str] = []
    for line in sql_text.splitlines():
        stripped = line.strip()
        if stripped.startswith("--") or not stripped:
            continue
        current.append(line)
        if stripped.endswith(";"):
            statements.append("\n".join(current))
            current = []
    if current:
        statements.append("\n".join(current))
    return statements


def to_markdown_table(headers: list[str], rows: list[tuple]) -> str:
    lines = [
        "| " + " | ".join(headers) + " |",
        "| " + " | ".join(["---"] * len(headers)) + " |",
    ]
    for row in rows:
        formatted = []
        for val in row:
            if val is None:
                formatted.append("NULL")
            elif isinstance(val, int):
                formatted.append(f"{val:,}")
            else:
                formatted.append(str(val))
        lines.append("| " + " | ".join(formatted) + " |")
    return "\n".join(lines)


def run_data_quality() -> None:
    sql_text = DQ_SQL_PATH.read_text(encoding="utf-8")
    statements = split_sql_statements(sql_text)

    md_parts = [
        "# Relatório de Qualidade de Dados (Camada RAW — Olist)\n",
        "Gerado automaticamente a partir de `sql/02_data_quality.sql`.\n",
    ]

    with get_connection() as conn:
        for idx, stmt in enumerate(statements):
            title = SECTION_TITLES[idx] if idx < len(SECTION_TITLES) else f"Consulta {idx + 1}"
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
    run_data_quality()
