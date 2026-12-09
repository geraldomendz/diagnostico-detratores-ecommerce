# Diagnóstico de Detratores em E-commerce (SQL + Power BI + LLM Validada)

> Projeto em construção — analisando ~100 mil pedidos do dataset público brasileiro da Olist para diagnosticar as causas de avaliações detratoras (notas 1 e 2) e priorizar ações de negócio por impacto.

## Objetivo
Responder, com rigor analítico e validação empírica da IA:
1. Quanto dos detratores (notas 1–2) está associado a atraso, não entrega, produto ou vendedor?
2. Como frete, prazo e parcelamento se relacionam com a taxa de detratores?
3. Quais temas dominam os comentários detratores por categoria, estado e vendedor?
4. Onde agir primeiro, priorizando por volume de detratores, GMV em risco e excesso acima da média?

## Estrutura do Repositório
- `data/raw/`: CSVs brutos baixados do Kaggle *(não versionados)*.
- `data/labels/`: `codebook.md` e amostra rotulada manualmente (`50 dev` / `150 test`).
- `prompts/`: prompts versionados utilizados na classificação.
- `sql/`: scripts de carga (`raw`), auditoria de qualidade, views limpas (`analytics`) e análises de negócio.
- `src/`: pipeline Python de carga, pré-processamento/mascaramento de PII, baseline de regex, classificador LLM em lotes com cache e avaliação.
- `tests/`: testes unitários offline e testes de integridade SQL (`pytest`).
- `reports/`: relatório de qualidade de dados, relatório de validação da IA e case executivo de 2 páginas.
- `bi/`: dashboard Power BI (3 páginas) e prints/GIF de demonstração.

## Licença dos Dados
Base pública **Brazilian E-Commerce Public Dataset by Olist** (Kaggle), de uso não comercial — utilizada exclusivamente para fins educacionais e de portfólio.
