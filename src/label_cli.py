"""CLI leve de terminal para rotulagem manual rápida e sem erros de digitação.

Lê e salva incrementalmente em `data/labels/amostra_rotulada_200.csv` após cada item,
permitindo pausar e retomar a qualquer momento.

Uso:
    python -m src.label_cli              # rotula todos os pendentes
    python -m src.label_cli --split dev  # rotula apenas os 50 do conjunto dev
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
CSV_PATH = ROOT_DIR / "data" / "labels" / "amostra_rotulada_200.csv"

THEMES = {
    "1": "nao_entregue_ou_cancelado",
    "2": "produto_defeituoso_ou_qualidade",
    "3": "produto_errado_ou_incompleto",
    "4": "atraso_entrega",
    "5": "atendimento_ou_frete_preco",
    "6": "outro_ou_sem_detalhe",
}

SENTIMENTS = {
    "1": "negativo",
    "2": "neutro_misto",
    "3": "positivo",
    "": "negativo",
}


def load_rows(path: Path) -> tuple[list[str], list[dict[str, str]]]:
    with path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        return list(reader.fieldnames or []), list(reader)


def save_rows(path: Path, fieldnames: list[str], rows: list[dict[str, str]]) -> None:
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


def print_menu() -> None:
    print("  Temas (ordem de desempate 1 -> 6):")
    for key, name in THEMES.items():
        print(f"    [{key}] {name}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Rotulagem manual interativa (200 reviews).")
    parser.add_argument("--split", choices=["dev", "test"], default=None)
    args = parser.parse_args()

    fieldnames, rows = load_rows(CSV_PATH)
    target_indices = [
        i
        for i, r in enumerate(rows)
        if (args.split is None or r["split"] == args.split)
        and not r["tema_principal"].strip()
    ]

    total_scope = sum(1 for r in rows if args.split is None or r["split"] == args.split)
    done_initially = total_scope - len(target_indices)

    print(f"\nProgresso atual: {done_initially}/{total_scope} rotulados.")
    if not target_indices:
        print("Todos os itens deste recorte já estão rotulados!")
        return

    print("Comandos: [q] sair e salvar | [p] pular item\n")
    done_now = done_initially

    for idx in target_indices:
        row = rows[idx]
        print("=" * 76)
        print(
            f"[{done_now + 1}/{total_scope}] sample_id={row['sample_id']} | "
            f"split={row['split']} | nota={row['review_score']}"
        )
        print("-" * 76)
        print(row["texto_mascarado"])
        print("-" * 76)
        print_menu()

        while True:
            t1 = input("  tema_principal [1-6, p=pular, q=sair]: ").strip().lower()
            if t1 == "q":
                save_rows(CSV_PATH, fieldnames, rows)
                print(f"\nProgresso salvo ({done_now}/{total_scope}). Até a próxima!")
                return
            if t1 == "p":
                break
            if t1 in THEMES:
                break
            print("  Opção inválida. Digite 1 a 6, p ou q.")

        if t1 == "p":
            continue

        while True:
            t2 = input("  tema_secundario [1-6 ou Enter=nenhum]: ").strip()
            if t2 == "" or (t2 in THEMES and t2 != t1):
                break
            print("  Digite 1-6 (diferente do principal) ou Enter.")

        while True:
            atraso = input("  cita_atraso [s/n]: ").strip().lower()
            if atraso in ("s", "n", "sim", "nao", "não", "true", "false"):
                cita_atraso = "true" if atraso in ("s", "sim", "true") else "false"
                break
            print("  Digite s ou n.")

        while True:
            sent = input("  sentimento [Enter/1=negativo, 2=neutro_misto, 3=positivo]: ").strip()
            if sent in SENTIMENTS:
                sentimento = SENTIMENTS[sent]
                break
            print("  Digite Enter, 1, 2 ou 3.")

        obs = input("  observacao [opcional, Enter=vazio]: ").strip()

        row["tema_principal"] = THEMES[t1]
        row["tema_secundario"] = THEMES[t2] if t2 else ""
        row["cita_atraso"] = cita_atraso
        row["sentimento"] = sentimento
        row["observacao"] = obs

        save_rows(CSV_PATH, fieldnames, rows)
        done_now += 1
        print(f"  ✓ Salvo! ({done_now}/{total_scope})\n")

    print(f"\nConcluído! {done_now}/{total_scope} comentários rotulados e salvos em {CSV_PATH}.")


if __name__ == "__main__":
    main()
