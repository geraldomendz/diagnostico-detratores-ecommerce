"""Testes unitários 100% offline (sem PostgreSQL nem chamadas de API)."""

from __future__ import annotations

import pytest

from src.text_prep import (
    combine_title_and_message,
    has_useful_text,
    mask_pii,
    prepare_review_text,
)


class TestCombineTitleAndMessage:
    def test_both_present(self):
        result = combine_title_and_message("Atrasou muito", "Chegou quebrado também.")
        assert result == "Atrasou muito — Chegou quebrado também."

    def test_only_title_preserved(self):
        result = combine_title_and_message("  Não recebi  ", None)
        assert result == "Não recebi"

    def test_only_message_preserved(self):
        result = combine_title_and_message("", "Produto veio\ncom defeito\tgrave.")
        assert result == "Produto veio com defeito grave."

    def test_both_empty_or_whitespace(self):
        assert combine_title_and_message(None, "   \n\t  ") == ""


class TestUsefulTextDetection:
    @pytest.mark.parametrize(
        "text",
        ["", "   ", ".", "...", "!!!", "—", "😢", None],
    )
    def test_non_useful_texts_rejected(self, text):
        assert has_useful_text(text) is False

    @pytest.mark.parametrize(
        "text",
        ["Péssimo", "10 dias de atraso", "Não chegou", "ok"],
    )
    def test_useful_texts_accepted(self, text):
        assert has_useful_text(text) is True


class TestPiiMasking:
    def test_masks_email(self):
        masked, counts = mask_pii("Favor responder no meu e-mail joao.silva@teste.com.br urgente")
        assert "[EMAIL]" in masked
        assert "joao.silva@teste.com.br" not in masked
        assert counts["email"] == 1

    def test_masks_formatted_cpf_and_cnpj(self):
        text = "Meu CPF 123.456.789-01 e CNPJ da empresa 12.345.678/0001-99"
        masked, counts = mask_pii(text)
        assert masked == "Meu CPF [DOC] e CNPJ da empresa [DOC]"
        assert counts["doc"] == 2

    def test_masks_labeled_unformatted_cpf(self):
        masked, counts = mask_pii("Segue cpf: 12345678901 para estorno")
        assert "12345678901" not in masked
        assert "[DOC]" in masked
        assert counts["doc"] == 1

    @pytest.mark.parametrize(
        "raw_phone",
        [
            "(11) 98765-4321",
            "+55 21 99999-8888",
            "11 3456-7890",
            "0800-722-1234",
            "99876-5432",
            "WhatsApp: 11987654321",
        ],
    )
    def test_masks_brazilian_phone_variants(self, raw_phone):
        masked, counts = mask_pii(f"Liguem no {raw_phone} por favor")
        assert "[TELEFONE]" in masked
        assert counts["telefone"] >= 1

    def test_does_not_corrupt_dates_prices_or_order_durations(self):
        text = (
            "Comprei em 12/05/2018 por R$ 159,90 e o prazo era de 15 dias úteis. "
            "Hoje já é 04/06/2018 e o produto de 220v ainda não chegou!"
        )
        masked, counts = mask_pii(text)
        assert masked == text
        assert sum(counts.values()) == 0


class TestPrepareReviewText:
    def test_end_to_end_pipeline(self):
        res = prepare_review_text(
            "Produto errado",
            "Pedi estorno pelo maria@email.com ou tel (31) 98888-7777, CPF 111.222.333-44.",
        )
        assert res.tem_texto_util is True
        assert res.emails_mascarados == 1
        assert res.telefones_mascarados == 1
        assert res.docs_mascarados == 1
        assert res.total_pii_mascarado == 3
        assert res.texto_mascarado == (
            "Produto errado — Pedi estorno pelo [EMAIL] ou tel [TELEFONE], CPF [DOC]."
        )

    def test_punctuation_only_returns_not_useful(self):
        res = prepare_review_text("...", "   ")
        assert res.tem_texto_util is False
        assert res.texto_mascarado == ""
        assert res.total_pii_mascarado == 0
