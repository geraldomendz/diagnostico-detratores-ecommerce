-- ============================================================================
-- 03_analytics_views.sql
-- Camada ANALYTICS: separação explícita de grãos para evitar fan-out e N:N
--
-- Decisões metodológicas documentadas (ver reports/data_quality_report.md):
--   1. order_reviews é N:N (547 pedidos com >1 review; 789 review_id em >1 pedido).
--      - fato_pedidos mantém o review mais recente por order_id (desempate determinístico).
--      - reviews_unicos_texto deduplica por review_id único para evitar dupla classificação na IA.
--   2. Separação estrita de grão:
--      - analytics.fato_pedidos: 1 linha = 1 order_id (99.441 linhas).
--      - analytics.fato_itens_pedidos: 1 linha = 1 item (112.650 linhas) — usar para categoria e vendedor.
--   3. order_estimated_delivery_date na Olist é sempre gravado às 00:00:00 (nível de dia).
--      Portanto, a comparação de atraso é feita no nível de data (::date) para não
--      classificar erroneamente 1.292 entregas feitas no próprio dia prometido como atraso.
--   4. Status logístico sempre em 4 grupos (não excluímos pedidos não entregues nem cancelados).
--   5. Categorias com sufixo '_2' (casa_conforto_2, eletrodomesticos_2) são consolidadas
--      na categoria base e produtos sem categoria recebem 'sem_categoria'.
--   6. Janela mensal limpa (mes_completo = TRUE): 2017-01 a 2018-08 (20 meses completos).
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS analytics;

-- ----------------------------------------------------------------------------
-- 0. Índices nas chaves de junção da camada RAW (acelera views, testes e Power BI)
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_raw_orders_order_id ON raw.orders (order_id);
CREATE INDEX IF NOT EXISTS idx_raw_orders_customer_id ON raw.orders (customer_id);
CREATE INDEX IF NOT EXISTS idx_raw_order_items_order_id ON raw.order_items (order_id);
CREATE INDEX IF NOT EXISTS idx_raw_order_items_product_id ON raw.order_items (product_id);
CREATE INDEX IF NOT EXISTS idx_raw_order_items_seller_id ON raw.order_items (seller_id);
CREATE INDEX IF NOT EXISTS idx_raw_order_payments_order_id ON raw.order_payments (order_id);
CREATE INDEX IF NOT EXISTS idx_raw_order_reviews_order_id ON raw.order_reviews (order_id);
CREATE INDEX IF NOT EXISTS idx_raw_order_reviews_review_id ON raw.order_reviews (review_id);
CREATE INDEX IF NOT EXISTS idx_raw_products_product_id ON raw.products (product_id);
CREATE INDEX IF NOT EXISTS idx_raw_customers_customer_id ON raw.customers (customer_id);
CREATE INDEX IF NOT EXISTS idx_raw_sellers_seller_id ON raw.sellers (seller_id);

-- Limpa views existentes em ordem de dependência para permitir recriação idempotente
DROP VIEW IF EXISTS analytics.reviews_unicos_texto CASCADE;
DROP VIEW IF EXISTS analytics.fato_itens_pedidos CASCADE;
DROP VIEW IF EXISTS analytics.fato_pedidos CASCADE;
DROP VIEW IF EXISTS analytics.dim_calendario CASCADE;
DROP VIEW IF EXISTS analytics.dim_clientes CASCADE;
DROP VIEW IF EXISTS analytics.dim_vendedores CASCADE;
DROP VIEW IF EXISTS analytics.dim_produtos CASCADE;

-- ----------------------------------------------------------------------------
-- 1. DIMENSÃO PRODUTOS (1 linha = 1 product_id)
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.dim_produtos AS
WITH base AS (
    SELECT
        p.product_id,
        p.product_category_name AS categoria_original,
        COALESCE(
            REGEXP_REPLACE(NULLIF(TRIM(p.product_category_name), ''), '_2$', ''),
            'sem_categoria'
        ) AS categoria,
        p.product_weight_g,
        p.product_length_cm,
        p.product_height_cm,
        p.product_width_cm,
        p.product_photos_qty
    FROM raw.products p
)
SELECT
    b.product_id,
    b.categoria_original,
    b.categoria,
    COALESCE(t.product_category_name_english, b.categoria) AS categoria_en,
    b.product_weight_g,
    b.product_length_cm,
    b.product_height_cm,
    b.product_width_cm,
    b.product_photos_qty
FROM base b
LEFT JOIN raw.product_category_translation t
    ON t.product_category_name = b.categoria;

-- ----------------------------------------------------------------------------
-- 2. DIMENSÃO VENDEDORES (1 linha = 1 seller_id)
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.dim_vendedores AS
SELECT
    seller_id,
    seller_zip_code_prefix,
    seller_city,
    seller_state
FROM raw.sellers;

-- ----------------------------------------------------------------------------
-- 3. DIMENSÃO CLIENTES (1 linha = 1 customer_id)
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.dim_clientes AS
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    customer_city,
    customer_state
FROM raw.customers;

-- ----------------------------------------------------------------------------
-- 4. DIMENSÃO CALENDÁRIO (1 linha = 1 dia no intervalo de compras)
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.dim_calendario AS
WITH limites AS (
    SELECT
        MIN(order_purchase_timestamp::date) AS data_min,
        MAX(order_purchase_timestamp::date) AS data_max
    FROM raw.orders
),
datas AS (
    SELECT generate_series(data_min, data_max, INTERVAL '1 day')::date AS data
    FROM limites
)
SELECT
    data,
    EXTRACT(YEAR FROM data)::INTEGER AS ano,
    EXTRACT(MONTH FROM data)::INTEGER AS mes,
    TO_CHAR(data, 'YYYY-MM') AS ano_mes,
    EXTRACT(QUARTER FROM data)::INTEGER AS trimestre,
    EXTRACT(ISODOW FROM data)::INTEGER AS dia_semana_iso,
    (TO_CHAR(data, 'YYYY-MM') BETWEEN '2017-01' AND '2018-08') AS mes_completo
FROM datas;

-- ----------------------------------------------------------------------------
-- 5. FATO PEDIDOS (GRÃO ESTRITO: 1 linha = 1 order_id)
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.fato_pedidos AS
WITH itens_agg AS (
    SELECT
        oi.order_id,
        COUNT(*) AS qtd_itens,
        COUNT(DISTINCT dp.categoria) AS qtd_categorias,
        COUNT(DISTINCT oi.seller_id) AS qtd_vendedores,
        SUM(oi.price)::NUMERIC(12, 2) AS valor_produtos,
        SUM(oi.freight_value)::NUMERIC(12, 2) AS valor_frete,
        SUM(oi.price + oi.freight_value)::NUMERIC(12, 2) AS gmv_total
    FROM raw.order_items oi
    LEFT JOIN analytics.dim_produtos dp ON dp.product_id = oi.product_id
    GROUP BY oi.order_id
),
pagamentos_por_tipo AS (
    SELECT
        order_id,
        payment_type,
        SUM(payment_value) AS total_tipo,
        MIN(payment_sequential) AS primeira_seq
    FROM raw.order_payments
    GROUP BY order_id, payment_type
),
tipo_pagamento_principal AS (
    SELECT DISTINCT ON (order_id)
        order_id,
        payment_type AS tipo_pagamento_principal
    FROM pagamentos_por_tipo
    ORDER BY order_id, total_tipo DESC, primeira_seq ASC
),
pagamentos_agg AS (
    SELECT
        op.order_id,
        COUNT(*) AS qtd_pagamentos,
        SUM(op.payment_value)::NUMERIC(12, 2) AS valor_pago_total,
        MAX(op.payment_installments) AS max_parcelas
    FROM raw.order_payments op
    GROUP BY op.order_id
),
reviews_por_pedido_cnt AS (
    SELECT
        order_id,
        COUNT(*) AS qtd_reviews_pedido
    FROM raw.order_reviews
    GROUP BY order_id
),
review_mais_recente AS (
    -- Regra explícita para os 547 pedidos com múltiplos reviews:
    -- manter o review mais recente por review_creation_date, desempatando por
    -- review_answer_timestamp e review_id (100% determinístico).
    SELECT DISTINCT ON (r.order_id)
        r.order_id,
        r.review_id,
        r.review_score,
        r.review_creation_date,
        r.review_answer_timestamp,
        NULLIF(
            TRIM(CONCAT_WS(' — ',
                NULLIF(TRIM(r.review_comment_title), ''),
                NULLIF(TRIM(r.review_comment_message), '')
            )),
            ''
        ) AS texto_review
    FROM raw.order_reviews r
    ORDER BY
        r.order_id,
        r.review_creation_date DESC,
        r.review_answer_timestamp DESC,
        r.review_id DESC
),
base_pedidos AS (
    SELECT
        o.order_id,
        o.customer_id,
        c.customer_unique_id,
        c.customer_city,
        c.customer_state,
        o.order_status,
        o.order_purchase_timestamp,
        o.order_purchase_timestamp::date AS data_compra,
        TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS ano_mes,
        (TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') BETWEEN '2017-01' AND '2018-08') AS mes_completo,
        o.order_approved_at,
        o.order_delivered_carrier_date,
        o.order_delivered_customer_date,
        o.order_estimated_delivery_date,
        CASE
            WHEN o.order_status = 'delivered'
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date::date <= o.order_estimated_delivery_date::date
                THEN 'Entregue no prazo'
            WHEN o.order_status = 'delivered'
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date::date > o.order_estimated_delivery_date::date
                THEN 'Entregue com atraso'
            WHEN o.order_status IN ('canceled', 'unavailable')
                THEN 'Cancelado / Indisponível'
            ELSE 'Não entregue / Em aberto'
        END AS status_logistico,
        (o.order_estimated_delivery_date::date - o.order_purchase_timestamp::date) AS prazo_estimado_dias,
        CASE
            WHEN o.order_status = 'delivered' AND o.order_delivered_customer_date IS NOT NULL
                THEN (o.order_delivered_customer_date::date - o.order_purchase_timestamp::date)
        END AS prazo_real_dias,
        CASE
            WHEN o.order_status = 'delivered' AND o.order_delivered_customer_date IS NOT NULL
                THEN (o.order_delivered_customer_date::date - o.order_estimated_delivery_date::date)
        END AS dias_atraso,
        COALESCE(i.qtd_itens, 0)::INTEGER AS qtd_itens,
        COALESCE(i.qtd_categorias, 0)::INTEGER AS qtd_categorias,
        COALESCE(i.qtd_vendedores, 0)::INTEGER AS qtd_vendedores,
        COALESCE(i.valor_produtos, 0.00)::NUMERIC(12, 2) AS valor_produtos,
        COALESCE(i.valor_frete, 0.00)::NUMERIC(12, 2) AS valor_frete,
        COALESCE(i.gmv_total, 0.00)::NUMERIC(12, 2) AS gmv_total,
        CASE
            WHEN COALESCE(i.valor_produtos, 0) > 0
                THEN ROUND(100.0 * i.valor_frete / i.valor_produtos, 2)
        END AS pct_frete_sobre_produtos,
        (COALESCE(i.qtd_itens, 0) > 1) AS pedido_multi_item,
        (COALESCE(i.qtd_categorias, 0) > 1) AS pedido_multi_categoria,
        (COALESCE(i.qtd_vendedores, 0) > 1) AS pedido_multi_vendedor,
        COALESCE(p.qtd_pagamentos, 0)::INTEGER AS qtd_pagamentos,
        COALESCE(p.valor_pago_total, 0.00)::NUMERIC(12, 2) AS valor_pago_total,
        p.max_parcelas,
        tp.tipo_pagamento_principal,
        r.review_id,
        r.review_score,
        r.review_creation_date,
        COALESCE(rc.qtd_reviews_pedido, 0)::INTEGER AS qtd_reviews_pedido,
        (r.review_score IS NOT NULL) AS tem_avaliacao,
        CASE
            WHEN r.review_score IN (1, 2) THEN 'Detrator'
            WHEN r.review_score = 3 THEN 'Passivo'
            WHEN r.review_score IN (4, 5) THEN 'Promotor'
            ELSE 'Sem avaliação'
        END AS classificacao_nps,
        CASE WHEN r.review_score IS NOT NULL THEN (r.review_score IN (1, 2)) END AS is_detrator,
        CASE WHEN r.review_score IS NOT NULL THEN (r.review_score = 3) END AS is_passivo,
        CASE WHEN r.review_score IS NOT NULL THEN (r.review_score IN (4, 5)) END AS is_promotor,
        COALESCE(r.texto_review ~ '[[:alnum:]]', FALSE) AS tem_texto_util
    FROM raw.orders o
    LEFT JOIN analytics.dim_clientes c ON c.customer_id = o.customer_id
    LEFT JOIN itens_agg i ON i.order_id = o.order_id
    LEFT JOIN pagamentos_agg p ON p.order_id = o.order_id
    LEFT JOIN tipo_pagamento_principal tp ON tp.order_id = o.order_id
    LEFT JOIN review_mais_recente r ON r.order_id = o.order_id
    LEFT JOIN reviews_por_pedido_cnt rc ON rc.order_id = o.order_id
)
SELECT
    bp.*,
    CASE
        WHEN bp.dias_atraso IS NOT NULL THEN GREATEST(0, bp.dias_atraso)
    END AS atraso_dias_positivos,
    CASE
        WHEN bp.status_logistico <> 'Entregue com atraso' THEN bp.status_logistico
        WHEN bp.dias_atraso BETWEEN 1 AND 3 THEN 'Atraso 1–3 dias'
        WHEN bp.dias_atraso BETWEEN 4 AND 7 THEN 'Atraso 4–7 dias'
        WHEN bp.dias_atraso BETWEEN 8 AND 15 THEN 'Atraso 8–15 dias'
        ELSE 'Atraso 16+ dias'
    END AS faixa_atraso
FROM base_pedidos bp;

-- ----------------------------------------------------------------------------
-- 6. FATO ITENS PEDIDOS (GRÃO ESTRITO: 1 linha = 1 item de pedido)
-- Usar exclusivamente para análises por categoria de produto e vendedor.
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.fato_itens_pedidos AS
SELECT
    oi.order_id,
    oi.order_item_id,
    oi.product_id,
    oi.seller_id,
    dp.categoria,
    dp.categoria_en,
    dv.seller_city,
    dv.seller_state,
    fp.customer_state,
    fp.data_compra,
    fp.ano_mes,
    fp.mes_completo,
    fp.order_status,
    fp.status_logistico,
    fp.dias_atraso,
    fp.faixa_atraso,
    oi.shipping_limit_date,
    oi.price,
    oi.freight_value,
    (oi.price + oi.freight_value)::NUMERIC(12, 2) AS item_gmv,
    CASE
        WHEN oi.price > 0 THEN ROUND(100.0 * oi.freight_value / oi.price, 2)
    END AS pct_frete_item,
    fp.review_id,
    fp.review_score,
    fp.tem_avaliacao,
    fp.classificacao_nps,
    fp.is_detrator,
    fp.is_passivo,
    fp.is_promotor,
    fp.pedido_multi_categoria,
    fp.pedido_multi_vendedor
FROM raw.order_items oi
INNER JOIN analytics.fato_pedidos fp ON fp.order_id = oi.order_id
LEFT JOIN analytics.dim_produtos dp ON dp.product_id = oi.product_id
LEFT JOIN analytics.dim_vendedores dv ON dv.seller_id = oi.seller_id;

-- ----------------------------------------------------------------------------
-- 7. REVIEWS ÚNICOS TEXTO (GRÃO ESTRITO: 1 linha = 1 review_id)
-- Base deduplicada para pré-processamento PII, amostragem e classificação LLM.
-- ----------------------------------------------------------------------------
CREATE VIEW analytics.reviews_unicos_texto AS
WITH reviews_dedup AS (
    SELECT DISTINCT ON (r.review_id)
        r.review_id,
        r.review_score,
        NULLIF(TRIM(r.review_comment_title), '') AS review_comment_title,
        NULLIF(TRIM(r.review_comment_message), '') AS review_comment_message,
        NULLIF(
            TRIM(CONCAT_WS(' — ',
                NULLIF(TRIM(r.review_comment_title), ''),
                NULLIF(TRIM(r.review_comment_message), '')
            )),
            ''
        ) AS texto_completo,
        r.review_creation_date,
        r.review_answer_timestamp
    FROM raw.order_reviews r
    ORDER BY
        r.review_id,
        r.review_creation_date DESC,
        r.review_answer_timestamp DESC,
        r.order_id ASC
),
pedidos_por_review AS (
    -- Quando um review_id aponta para >1 order_id (789 casos), associa o status
    -- logístico mais crítico e conta quantos pedidos compartilham aquele texto.
    SELECT
        r.review_id,
        COUNT(DISTINCT r.order_id)::INTEGER AS qtd_pedidos_associados,
        MIN(r.order_id) AS order_id_representativo,
        (ARRAY_AGG(
            fp.status_logistico
            ORDER BY
                CASE fp.status_logistico
                    WHEN 'Cancelado / Indisponível' THEN 1
                    WHEN 'Não entregue / Em aberto' THEN 2
                    WHEN 'Entregue com atraso' THEN 3
                    ELSE 4
                END ASC,
                r.order_id ASC
        ))[1] AS status_logistico_ref
    FROM raw.order_reviews r
    INNER JOIN analytics.fato_pedidos fp ON fp.order_id = r.order_id
    GROUP BY r.review_id
)
SELECT
    rd.review_id,
    rd.review_score,
    CASE
        WHEN rd.review_score IN (1, 2) THEN 'Detrator'
        WHEN rd.review_score = 3 THEN 'Passivo'
        ELSE 'Promotor'
    END AS classificacao_nps,
    (rd.review_score IN (1, 2)) AS is_detrator,
    rd.review_comment_title,
    rd.review_comment_message,
    rd.texto_completo,
    COALESCE(rd.texto_completo ~ '[[:alnum:]]', FALSE) AS tem_texto_util,
    (
        rd.review_comment_title IS NOT NULL
        AND rd.review_comment_message IS NULL
        AND COALESCE(rd.texto_completo ~ '[[:alnum:]]', FALSE)
    ) AS so_title_recuperado,
    (
        rd.review_score IN (1, 2)
        AND COALESCE(rd.texto_completo ~ '[[:alnum:]]', FALSE)
    ) AS elegivel_llm,
    rd.review_creation_date,
    rd.review_answer_timestamp,
    pr.qtd_pedidos_associados,
    pr.order_id_representativo,
    pr.status_logistico_ref
FROM reviews_dedup rd
INNER JOIN pedidos_por_review pr ON pr.review_id = rd.review_id;
