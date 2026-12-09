"""Pré-processamento de texto e mascaramento de PII para reviews de e-commerce.

Regras aplicadas antes de qualquer exportação pública ou envio à API de LLM:
1. Concatena `title` e `message` com separador ' — ', preservando avaliações
   cujo conteúdo útil existe apenas no título.
2. Normaliza espaços e quebras de linha sem destruir acentuação ou pontuação.
3. Mascara dados pessoais sensíveis (PII):
   - E-mails -> [EMAIL]
   - CPFs e CNPJs -> [DOC]
   - Telefones brasileiros (fixo/celular/+55/0800) -> [TELEFONE]
4. Preserva datas (dd/mm/aaaa), valores monetários (R$ 120,00) e números curtos.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

# 1. E-mails
EMAIL_RE = re.compile(
    r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b",
    re.IGNORECASE,
)

# 2. CNPJ (formatado: 00.000.000/0000-00) e CPF (formatado: 000.000.000-00)
CNPJ_FORMATTED_RE = re.compile(r"\b\d{2}\.\d{3}\.\d{3}/\d{4}-\d{2}\b")
CPF_FORMATTED_RE = re.compile(r"\b\d{3}\.\d{3}\.\d{3}-\d{2}\b")

# CPF/CNPJ sem pontuação quando precedido de rótulo explícito (ex.: "cpf 12345678901")
DOC_LABELED_RE = re.compile(
    r"(?i)(\b(?:cpf|cnpj|rg)\s*[:#\-]?\s*)(\d[\d.\-/]{7,17}\d)\b"
)

# 3. Telefones brasileiros:
#   - Com DDI/DDD: (+55) (11) 99999-8888, 11 98765-4321, (21) 3456-7890, (11)999998888
#   - 0800 / 0300 / 4003 / 4004 com separador
#   - Celular/fixo sem DDD com hífen (99999-8888 ou 3456-7890), evitando CEPs precedidos por "cep"
PHONE_WITH_DDD_RE = re.compile(
    r"(?<!\d)(?:\+?55\s*)?(?:\(\s*0?[1-9]\d\s*\)|\b0?[1-9]\d)\s*(?:9\d{4}|\d{4})[-.\s]?\d{4}\b"
)
PHONE_0800_RE = re.compile(r"\b0[38]00[-.\s]?\d{3}[-.\s]?\d{4}\b")
PHONE_LOCAL_HYPHEN_RE = re.compile(
    r"(?<!\d)(?<!cep\s)(?<!cep:\s)\b(?:9\d{4}|[2-5]\d{3})-\d{4}\b",
    re.IGNORECASE,
)
PHONE_LABELED_RE = re.compile(
    r"(?i)(\b(?:tel(?:efone)?|cel(?:ular)?|whats(?:app)?|zap|fone|contato)\s*[:#\-]?\s*)(\+?\d[\d\s().\-]{7,16}\d)\b"
)

# Normalização de espaços e verificação de texto alfanumérico útil
WHITESPACE_RE = re.compile(r"\s+")
HAS_ALNUM_RE = re.compile(r"[0-9A-Za-zÀ-ÖØ-öø-ÿ]")


@dataclass(frozen=True)
class PreparedText:
    """Resultado do pré-processamento e mascaramento de um review."""

    texto_limpo: str
    texto_mascarado: str
    tem_texto_util: bool
    emails_mascarados: int
    docs_mascarados: int
    telefones_mascarados: int

    @property
    def total_pii_mascarado(self) -> int:
        return self.emails_mascarados + self.docs_mascarados + self.telefones_mascarados


def _clean_part(value: str | None) -> str:
    if value is None:
        return ""
    return WHITESPACE_RE.sub(" ", str(value)).strip()


def combine_title_and_message(title: str | None, message: str | None) -> str:
    """Concatena título e mensagem no padrão 'título — mensagem' sem partes vazias."""
    parts = [p for p in (_clean_part(title), _clean_part(message)) if p]
    return " — ".join(parts)


def has_useful_text(text: str | None) -> bool:
    """Retorna True se o texto contém pelo menos um caractere alfanumérico."""
    if not text:
        return False
    return bool(HAS_ALNUM_RE.search(text))


def mask_pii(text: str) -> tuple[str, dict[str, int]]:
    """Substitui possíveis e-mails, CPFs/CNPJs e telefones por placeholders seguros."""
    counts = {"email": 0, "doc": 0, "telefone": 0}
    if not text:
        return "", counts

    masked, n = EMAIL_RE.subn("[EMAIL]", text)
    counts["email"] += n

    masked, n = CNPJ_FORMATTED_RE.subn("[DOC]", masked)
    counts["doc"] += n

    masked, n = CPF_FORMATTED_RE.subn("[DOC]", masked)
    counts["doc"] += n

    masked, n = DOC_LABELED_RE.subn(r"\1[DOC]", masked)
    counts["doc"] += n

    masked, n = PHONE_0800_RE.subn("[TELEFONE]", masked)
    counts["telefone"] += n

    masked, n = PHONE_WITH_DDD_RE.subn("[TELEFONE]", masked)
    counts["telefone"] += n

    masked, n = PHONE_LABELED_RE.subn(r"\1[TELEFONE]", masked)
    counts["telefone"] += n

    masked, n = PHONE_LOCAL_HYPHEN_RE.subn("[TELEFONE]", masked)
    counts["telefone"] += n

    masked = WHITESPACE_RE.sub(" ", masked).strip()
    return masked, counts


def prepare_review_text(title: str | None, message: str | None) -> PreparedText:
    """Pipeline completo: concatenação, limpeza, máscara PII e checagem de utilidade."""
    texto_limpo = combine_title_and_message(title, message)
    tem_util = has_useful_text(texto_limpo)
    if not tem_util:
        return PreparedText(
            texto_limpo="",
            texto_mascarado="",
            tem_texto_util=False,
            emails_mascarados=0,
            docs_mascarados=0,
            telefones_mascarados=0,
        )

    texto_mascarado, counts = mask_pii(texto_limpo)
    return PreparedText(
        texto_limpo=texto_limpo,
        texto_mascarado=texto_mascarado,
        tem_texto_util=True,
        emails_mascarados=counts["email"],
        docs_mascarados=counts["doc"],
        telefones_mascarados=counts["telefone"],
    )
