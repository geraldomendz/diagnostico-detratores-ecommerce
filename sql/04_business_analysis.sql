-- ============================================================================
-- 04_business_analysis.sql
-- Análises SQL de Negócio — Bloco 1 (Dia 4): Perguntas 1, 2 e Viés de Resposta
--
-- Regras metodológicas aplicadas:
--   - Linguagem de ASSOCIAÇÃO (nunca causalidade).
--   - Métricas globais de pedido (logística, frete, prazo, pagamento, UF, série mensal)
--     consultam exclusivamente analytics.fato_pedidos (grão: 1 linha = 1 order_id).
--   - Análises de categoria e vendedor consultam analytics.fato_itens_pedidos
--     agregando pedidos distintos por segmento para evitar dupla contagem em multi-item.
--   - Série mensal utiliza mes_completo = TRUE (2017-01 a 2018-08, 20 meses completos).
--   - Detratores em Excesso = pedidos_avaliados * MAX(0, taxa_segmento - taxa_media).
-- ============================================================================

-- 1. PERGUNTA 1A — DETRATORES (1-2), PASSIVOS (3) E GMV POR STATUS LOGÍSTICO
WITH base AS (
    SELECT * FROM analytics.fato_pedidos
),
totais AS (
    SELECT COUNT(*) FILTER (WHERE is_detrator) AS total_detratores
    FROM base
)
SELECT
    b.status_logistico,
    COUNT(*) AS pedidos,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_pedidos,
    COUNT(*) FILTER (WHERE b.tem_avaliacao) AS avaliados,
    COUNT(*) FILTER (WHERE b.is_detrator) AS detratores,
    ROUND(100.0 * COUNT(*) FILTER (WHERE b.is_detrator) / NULLIF(COUNT(*) FILTER (WHERE b.tem_avaliacao), 0), 2) AS pct_detratores,
    ROUND(100.0 * COUNT(*) FILTER (WHERE b.is_detrator) / NULLIF(MAX(t.total_detratores), 0), 2) AS share_detratores,
    ROUND(100.0 * COUNT(*) FILTER (WHERE b.is_passivo) / NULLIF(COUNT(*) FILTER (WHERE b.tem_avaliacao), 0), 2) AS pct_passivos,
    ROUND(AVG(b.review_score), 2) AS nota_media,
    ROUND(SUM(b.gmv_total), 2) AS gmv_total,
    ROUND(COALESCE(SUM(b.gmv_total) FILTER (WHERE b.is_detrator), 0), 2) AS gmv_detratores
FROM base b
CROSS JOIN totais t
GROUP BY b.status_logistico
ORDER BY detratores DESC;

-- 2. PERGUNTA 1B — CURVA DE DETRATORES POR FAIXA DE DIAS DE ATRASO
SELECT
    faixa_atraso,
    COUNT(*) AS pedidos,
    COUNT(*) FILTER (WHERE tem_avaliacao) AS avaliados,
    COUNT(*) FILTER (WHERE is_detrator) AS detratores,
    ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator) / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0), 2) AS pct_detratores,
    ROUND(100.0 * COUNT(*) FILTER (WHERE is_passivo) / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0), 2) AS pct_passivos,
    ROUND(AVG(review_score), 2) AS nota_media,
    ROUND(AVG(dias_atraso), 1) AS media_dias_atraso
FROM analytics.fato_pedidos
GROUP BY faixa_atraso
ORDER BY
    CASE faixa_atraso
        WHEN 'Entregue no prazo' THEN 1
        WHEN 'Atraso 1–3 dias' THEN 2
        WHEN 'Atraso 4–7 dias' THEN 3
        WHEN 'Atraso 8–15 dias' THEN 4
        WHEN 'Atraso 16+ dias' THEN 5
        WHEN 'Não entregue / Em aberto' THEN 6
        WHEN 'Cancelado / Indisponível' THEN 7
        ELSE 8
    END;

-- 3. SÉRIE MENSAL LIMPA (2017-01 a 2018-08 — APENAS MESES COMPLETOS)
SELECT
    ano_mes,
    COUNT(*) AS pedidos,
    COUNT(*) FILTER (WHERE tem_avaliacao) AS avaliados,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico IN ('Não entregue / Em aberto', 'Cancelado / Indisponível')) / COUNT(*), 2) AS pct_nao_entregue_canc,
    COUNT(*) FILTER (WHERE is_detrator) AS detratores,
    ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator) / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0), 2) AS pct_detratores,
    ROUND(AVG(review_score), 2) AS nota_media,
    ROUND(COALESCE(SUM(gmv_total) FILTER (WHERE is_detrator), 0), 2) AS gmv_detratores
FROM analytics.fato_pedidos
WHERE mes_completo IS TRUE
GROUP BY ano_mes
ORDER BY ano_mes;

-- 4. PERGUNTA 2A — ASSOCIAÇÃO COM FRETE (% SOBRE VALOR DOS PRODUTOS)
-- Compara o total vs. recorte controlado (apenas pedidos entregues no prazo).
WITH faixas AS (
    SELECT
        *,
        CASE
            WHEN pct_frete_sobre_produtos <= 10 THEN '1. Até 10%'
            WHEN pct_frete_sobre_produtos <= 20 THEN '2. 10% a 20%'
            WHEN pct_frete_sobre_produtos <= 35 THEN '3. 20% a 35%'
            WHEN pct_frete_sobre_produtos <= 50 THEN '4. 35% a 50%'
            ELSE '5. Acima de 50%'
        END AS faixa_frete
    FROM analytics.fato_pedidos
    WHERE pct_frete_sobre_produtos IS NOT NULL
      AND tem_avaliacao IS TRUE
)
SELECT
    faixa_frete,
    COUNT(*) AS avaliados,
    ROUND(AVG(valor_produtos), 2) AS ticket_medio_prod,
    ROUND(AVG(valor_frete), 2) AS frete_medio,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
    ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator) / COUNT(*), 2) AS pct_detratores_geral,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE is_detrator AND status_logistico = 'Entregue no prazo')
        / NULLIF(COUNT(*) FILTER (WHERE status_logistico = 'Entregue no prazo'), 0),
        2
    ) AS pct_detratores_no_prazo
FROM faixas
GROUP BY faixa_frete
ORDER BY faixa_frete;

-- 5. PERGUNTA 2B — ASSOCIAÇÃO COM PRAZO ESTIMADO DE ENTREGA (EM DIAS)
-- Avalia se prazos prometidos longos se associam a mais detratores mesmo entregando no prazo.
WITH faixas AS (
    SELECT
        *,
        CASE
            WHEN prazo_estimado_dias <= 10 THEN '1. Até 10 dias'
            WHEN prazo_estimado_dias <= 20 THEN '2. 11 a 20 dias'
            WHEN prazo_estimado_dias <= 30 THEN '3. 21 a 30 dias'
            WHEN prazo_estimado_dias <= 45 THEN '4. 31 a 45 dias'
            ELSE '5. Acima de 45 dias'
        END AS faixa_prazo_estimado
    FROM analytics.fato_pedidos
    WHERE tem_avaliacao IS TRUE
)
SELECT
    faixa_prazo_estimado,
    COUNT(*) AS avaliados,
    ROUND(AVG(prazo_real_dias), 1) AS media_prazo_real,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
    ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator) / COUNT(*), 2) AS pct_detratores_geral,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE is_detrator AND status_logistico = 'Entregue no prazo')
        / NULLIF(COUNT(*) FILTER (WHERE status_logistico = 'Entregue no prazo'), 0),
        2
    ) AS pct_detratores_no_prazo
FROM faixas
GROUP BY faixa_prazo_estimado
ORDER BY faixa_prazo_estimado;

-- 6. PERGUNTA 2C — ASSOCIAÇÃO COM MEIO DE PAGAMENTO E PARCELAMENTO
WITH faixas_pag AS (
    SELECT
        *,
        CASE
            WHEN tipo_pagamento_principal <> 'credit_card' THEN '0. Não-cartão (' || COALESCE(tipo_pagamento_principal, 'sem_pag') || ')'
            WHEN max_parcelas <= 1 THEN '1. Cartão 1x'
            WHEN max_parcelas <= 3 THEN '2. Cartão 2–3x'
            WHEN max_parcelas <= 6 THEN '3. Cartão 4–6x'
            WHEN max_parcelas <= 10 THEN '4. Cartão 7–10x'
            ELSE '5. Cartão 11+x'
        END AS perfil_pagamento
    FROM analytics.fato_pedidos
    WHERE tem_avaliacao IS TRUE
)
SELECT
    perfil_pagamento,
    COUNT(*) AS avaliados,
    ROUND(AVG(gmv_total), 2) AS ticket_medio_gmv,
    ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
    ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator) / COUNT(*), 2) AS pct_detratores_geral,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE is_detrator AND status_logistico = 'Entregue no prazo')
        / NULLIF(COUNT(*) FILTER (WHERE status_logistico = 'Entregue no prazo'), 0),
        2
    ) AS pct_detratores_no_prazo
FROM faixas_pag
GROUP BY perfil_pagamento
ORDER BY perfil_pagamento;

-- 7. PERGUNTA 2D — DIAGNÓSTICO POR ESTADO (UF DO CLIENTE, n >= 100 AVALIADOS)
WITH media_global AS (
    SELECT
        COUNT(*) FILTER (WHERE is_detrator)::NUMERIC / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0) AS taxa_media
    FROM analytics.fato_pedidos
),
por_uf AS (
    SELECT
        customer_state AS uf,
        COUNT(*) AS pedidos,
        COUNT(*) FILTER (WHERE tem_avaliacao) AS avaliados,
        COUNT(*) FILTER (WHERE is_detrator) AS detratores,
        ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
        ROUND(AVG(prazo_estimado_dias), 1) AS media_prazo_est,
        ROUND(AVG(prazo_real_dias), 1) AS media_prazo_real,
        ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator) / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0), 2) AS pct_detratores,
        ROUND(COALESCE(SUM(gmv_total) FILTER (WHERE is_detrator), 0), 2) AS gmv_detratores
    FROM analytics.fato_pedidos
    GROUP BY customer_state
    HAVING COUNT(*) FILTER (WHERE tem_avaliacao) >= 100
)
SELECT
    u.uf,
    u.avaliados,
    u.detratores,
    u.pct_atraso,
    u.media_prazo_est,
    u.media_prazo_real,
    u.pct_detratores,
    ROUND(u.pct_detratores - (100.0 * m.taxa_media), 2) AS pp_vs_media,
    ROUND(u.avaliados * GREATEST(0, (u.detratores::NUMERIC / u.avaliados) - m.taxa_media), 0)::INTEGER AS detratores_em_excesso,
    u.gmv_detratores
FROM por_uf u
CROSS JOIN media_global m
ORDER BY detratores_em_excesso DESC, detratores DESC
LIMIT 15;

-- 8. PERGUNTA 2E — TOP 15 CATEGORIAS CRÍTICAS (GRÃO ITEM → PEDIDOS ÚNICOS POR CATEGORIA, n >= 100)
-- Nota: 0,79% dos pedidos (786) possuem mais de uma categoria e entram em cada categoria comprada.
WITH media_global AS (
    SELECT
        COUNT(*) FILTER (WHERE is_detrator)::NUMERIC / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0) AS taxa_media
    FROM analytics.fato_pedidos
),
pedido_categoria AS (
    -- Consolida itens repetidos da mesma categoria dentro do mesmo pedido
    SELECT
        order_id,
        categoria,
        MAX(status_logistico) AS status_logistico,
        BOOL_OR(tem_avaliacao) AS tem_avaliacao,
        BOOL_OR(COALESCE(is_detrator, FALSE)) AS is_detrator,
        SUM(item_gmv) AS categoria_gmv_pedido
    FROM analytics.fato_itens_pedidos
    GROUP BY order_id, categoria
),
por_cat AS (
    SELECT
        categoria,
        COUNT(*) FILTER (WHERE tem_avaliacao) AS pedidos_avaliados,
        COUNT(*) FILTER (WHERE is_detrator AND tem_avaliacao) AS pedidos_detratores,
        ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
        ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator AND tem_avaliacao) / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0), 2) AS pct_detratores,
        ROUND(COALESCE(SUM(categoria_gmv_pedido) FILTER (WHERE is_detrator AND tem_avaliacao), 0), 2) AS gmv_detratores
    FROM pedido_categoria
    GROUP BY categoria
    HAVING COUNT(*) FILTER (WHERE tem_avaliacao) >= 100
)
SELECT
    c.categoria,
    c.pedidos_avaliados,
    c.pedidos_detratores,
    c.pct_atraso,
    c.pct_detratores,
    ROUND(c.pct_detratores - (100.0 * m.taxa_media), 2) AS pp_vs_media,
    ROUND(c.pedidos_avaliados * GREATEST(0, (c.pedidos_detratores::NUMERIC / c.pedidos_avaliados) - m.taxa_media), 0)::INTEGER AS detratores_em_excesso,
    c.gmv_detratores
FROM por_cat c
CROSS JOIN media_global m
ORDER BY detratores_em_excesso DESC, c.pedidos_detratores DESC
LIMIT 15;

-- 9. PERGUNTA 2F — TOP 15 VENDEDORES CRÍTICOS (n >= 30 PEDIDOS AVALIADOS)
-- Nota: 1,29% dos pedidos (1.278) possuem mais de um vendedor.
WITH media_global AS (
    SELECT
        COUNT(*) FILTER (WHERE is_detrator)::NUMERIC / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0) AS taxa_media
    FROM analytics.fato_pedidos
),
pedido_vendedor AS (
    SELECT
        order_id,
        seller_id,
        MAX(seller_state) AS seller_state,
        MAX(status_logistico) AS status_logistico,
        BOOL_OR(tem_avaliacao) AS tem_avaliacao,
        BOOL_OR(COALESCE(is_detrator, FALSE)) AS is_detrator,
        SUM(item_gmv) AS vendedor_gmv_pedido
    FROM analytics.fato_itens_pedidos
    GROUP BY order_id, seller_id
),
por_vendedor AS (
    SELECT
        seller_id,
        MAX(seller_state) AS seller_state,
        COUNT(*) FILTER (WHERE tem_avaliacao) AS pedidos_avaliados,
        COUNT(*) FILTER (WHERE is_detrator AND tem_avaliacao) AS pedidos_detratores,
        ROUND(100.0 * COUNT(*) FILTER (WHERE status_logistico = 'Entregue com atraso') / COUNT(*), 2) AS pct_atraso,
        ROUND(100.0 * COUNT(*) FILTER (WHERE is_detrator AND tem_avaliacao) / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0), 2) AS pct_detratores,
        ROUND(COALESCE(SUM(vendedor_gmv_pedido) FILTER (WHERE is_detrator AND tem_avaliacao), 0), 2) AS gmv_detratores
    FROM pedido_vendedor
    GROUP BY seller_id
    HAVING COUNT(*) FILTER (WHERE tem_avaliacao) >= 30
)
SELECT
    LEFT(v.seller_id, 10) AS seller_id_curto,
    v.seller_state,
    v.pedidos_avaliados,
    v.pedidos_detratores,
    v.pct_atraso,
    v.pct_detratores,
    ROUND(v.pct_detratores - (100.0 * m.taxa_media), 2) AS pp_vs_media,
    ROUND(v.pedidos_avaliados * GREATEST(0, (v.pedidos_detratores::NUMERIC / v.pedidos_avaliados) - m.taxa_media), 0)::INTEGER AS detratores_em_excesso,
    v.gmv_detratores
FROM por_vendedor v
CROSS JOIN media_global m
ORDER BY detratores_em_excesso DESC, v.pedidos_detratores DESC
LIMIT 15;

-- 10. CHECAGEM DE VIÉS DE RESPOSTA A — TAXA DE COMENTÁRIO POR STATUS LOGÍSTICO (GERAL E DETRATORES)
SELECT
    status_logistico,
    COUNT(*) FILTER (WHERE tem_avaliacao) AS avaliados,
    COUNT(*) FILTER (WHERE tem_avaliacao AND tem_texto_util) AS com_texto_geral,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE tem_avaliacao AND tem_texto_util)
        / NULLIF(COUNT(*) FILTER (WHERE tem_avaliacao), 0),
        2
    ) AS pct_texto_geral,
    COUNT(*) FILTER (WHERE is_detrator) AS detratores,
    COUNT(*) FILTER (WHERE is_detrator AND tem_texto_util) AS detratores_com_texto,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE is_detrator AND tem_texto_util)
        / NULLIF(COUNT(*) FILTER (WHERE is_detrator), 0),
        2
    ) AS pct_texto_entre_detratores
FROM analytics.fato_pedidos
GROUP BY status_logistico
ORDER BY avaliados DESC;

-- 11. CHECAGEM DE VIÉS DE RESPOSTA B — TAXA DE COMENTÁRIO POR NOTA E STATUS LOGÍSTICO (DETRATORES 1 vs 2)
SELECT
    status_logistico,
    review_score,
    COUNT(*) AS pedidos_avaliados,
    COUNT(*) FILTER (WHERE tem_texto_util) AS com_texto_util,
    ROUND(100.0 * COUNT(*) FILTER (WHERE tem_texto_util) / COUNT(*), 2) AS pct_com_texto
FROM analytics.fato_pedidos
WHERE review_score IN (1, 2)
GROUP BY status_logistico, review_score
ORDER BY status_logistico, review_score;
