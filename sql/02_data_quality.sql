-- ============================================================================
-- 02_data_quality.sql
-- Auditoria completa de qualidade de dados na camada RAW da Olist
-- ============================================================================

-- 1. VOLUMETRIA GERAL
SELECT 'raw.customers' AS tabela, COUNT(*) AS linhas FROM raw.customers
UNION ALL SELECT 'raw.geolocation', COUNT(*) FROM raw.geolocation
UNION ALL SELECT 'raw.orders', COUNT(*) FROM raw.orders
UNION ALL SELECT 'raw.order_items', COUNT(*) FROM raw.order_items
UNION ALL SELECT 'raw.order_payments', COUNT(*) FROM raw.order_payments
UNION ALL SELECT 'raw.order_reviews', COUNT(*) FROM raw.order_reviews
UNION ALL SELECT 'raw.products', COUNT(*) FROM raw.products
UNION ALL SELECT 'raw.sellers', COUNT(*) FROM raw.sellers
UNION ALL SELECT 'raw.product_category_translation', COUNT(*) FROM raw.product_category_translation
ORDER BY tabela;

-- 2. DUPLICIDADE N:N EM ORDER_REVIEWS
SELECT
    COUNT(*) AS total_linhas,
    COUNT(DISTINCT review_id) AS review_ids_unicos,
    COUNT(DISTINCT order_id) AS order_ids_unicos,
    COUNT(*) - COUNT(DISTINCT (review_id, order_id)) AS pares_duplicados,
    (SELECT COUNT(*) FROM (SELECT order_id FROM raw.order_reviews GROUP BY order_id HAVING COUNT(*) > 1) t) AS pedidos_com_multiplos_reviews,
    (SELECT COUNT(*) FROM (SELECT review_id FROM raw.order_reviews GROUP BY review_id HAVING COUNT(*) > 1) t) AS reviews_em_multiplos_pedidos
FROM raw.order_reviews;

-- 3. RISCO DE FAN-OUT: PEDIDOS MULTI-ITEM, MULTI-CATEGORIA, MULTI-VENDEDOR E MULTI-PAGAMENTO
WITH itens_por_pedido AS (
    SELECT
        oi.order_id,
        COUNT(*) AS qtd_itens,
        COUNT(DISTINCT COALESCE(p.product_category_name, 'sem_categoria')) AS qtd_categorias,
        COUNT(DISTINCT oi.seller_id) AS qtd_vendedores
    FROM raw.order_items oi
    LEFT JOIN raw.products p ON p.product_id = oi.product_id
    GROUP BY oi.order_id
),
pagamentos_por_pedido AS (
    SELECT order_id, COUNT(*) AS qtd_pagamentos
    FROM raw.order_payments
    GROUP BY order_id
)
SELECT
    COUNT(o.order_id) AS total_pedidos,
    COUNT(*) FILTER (WHERE i.order_id IS NULL) AS pedidos_sem_itens,
    COUNT(*) FILTER (WHERE p.order_id IS NULL) AS pedidos_sem_pagamento,
    COUNT(*) FILTER (WHERE i.qtd_itens > 1) AS pedidos_multi_item,
    ROUND(100.0 * COUNT(*) FILTER (WHERE i.qtd_itens > 1) / COUNT(o.order_id), 2) AS pct_multi_item,
    COUNT(*) FILTER (WHERE i.qtd_categorias > 1) AS pedidos_multi_categoria,
    ROUND(100.0 * COUNT(*) FILTER (WHERE i.qtd_categorias > 1) / COUNT(o.order_id), 2) AS pct_multi_categoria,
    COUNT(*) FILTER (WHERE i.qtd_vendedores > 1) AS pedidos_multi_vendedor,
    ROUND(100.0 * COUNT(*) FILTER (WHERE i.qtd_vendedores > 1) / COUNT(o.order_id), 2) AS pct_multi_vendedor,
    COUNT(*) FILTER (WHERE p.qtd_pagamentos > 1) AS pedidos_multi_pagamento
FROM raw.orders o
LEFT JOIN itens_por_pedido i ON i.order_id = o.order_id
LEFT JOIN pagamentos_por_pedido p ON p.order_id = o.order_id;

-- 4. ANOMALIAS DE DATAS E STATUS
SELECT
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_purchase_timestamp) AS entregue_antes_compra,
    COUNT(*) FILTER (WHERE order_approved_at < order_purchase_timestamp) AS aprovado_antes_compra,
    COUNT(*) FILTER (WHERE order_delivered_customer_date < order_delivered_carrier_date) AS cliente_antes_transportadora,
    COUNT(*) FILTER (WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL) AS delivered_sem_data_entrega,
    COUNT(*) FILTER (WHERE order_status <> 'delivered' AND order_delivered_customer_date IS NOT NULL) AS nao_delivered_com_data_entrega,
    COUNT(*) FILTER (WHERE order_approved_at IS NULL AND order_status = 'delivered') AS delivered_sem_aprovacao
FROM raw.orders;

-- 5. DIVERGÊNCIA FINANCEIRA (PAGAMENTO vs. ITENS + FRETE)
WITH itens_sum AS (
    SELECT order_id, SUM(price + freight_value) AS total_itens_frete
    FROM raw.order_items
    GROUP BY order_id
),
pag_sum AS (
    SELECT order_id, SUM(payment_value) AS total_pago
    FROM raw.order_payments
    GROUP BY order_id
)
SELECT
    COUNT(*) AS pedidos_com_itens_e_pagamento,
    COUNT(*) FILTER (WHERE ABS(p.total_pago - i.total_itens_frete) > 1.00) AS divergencia_acima_1_real,
    ROUND(100.0 * COUNT(*) FILTER (WHERE ABS(p.total_pago - i.total_itens_frete) > 1.00) / COUNT(*), 2) AS pct_divergencia
FROM itens_sum i
INNER JOIN pag_sum p ON p.order_id = i.order_id;

-- 6. PRODUTOS SEM CATEGORIA E CATEGORIAS DUPLICADAS (_2)
SELECT
    COUNT(*) AS total_produtos,
    COUNT(*) FILTER (WHERE product_category_name IS NULL) AS produtos_sem_categoria,
    COUNT(DISTINCT product_category_name) AS categorias_distintas,
    COUNT(DISTINCT product_category_name) FILTER (WHERE product_category_name LIKE '%_2') AS categorias_sufixo_2
FROM raw.products;

-- 7. SÉRIE MENSAL (IDENTIFICAÇÃO DE MESES INCOMPLETOS NOS EXTREMOS)
SELECT
    TO_CHAR(order_purchase_timestamp, 'YYYY-MM') AS ano_mes,
    COUNT(*) AS qtd_pedidos,
    MIN(order_purchase_timestamp::date) AS primeira_data,
    MAX(order_purchase_timestamp::date) AS ultima_data
FROM raw.orders
GROUP BY 1
ORDER BY 1;

-- 8. COBERTURA DE TEXTO EM REVIEWS (TITLE + MESSAGE) POR NOTA
WITH reviews_dedup AS (
    SELECT DISTINCT ON (review_id)
        review_id,
        review_score,
        NULLIF(TRIM(review_comment_title), '') AS title_clean,
        NULLIF(TRIM(review_comment_message), '') AS msg_clean,
        TRIM(CONCAT_WS(' — ',
            NULLIF(TRIM(review_comment_title), ''),
            NULLIF(TRIM(review_comment_message), '')
        )) AS texto_completo
    FROM raw.order_reviews
    ORDER BY review_id, review_creation_date DESC
)
SELECT
    review_score,
    COUNT(*) AS reviews_unicos,
    COUNT(*) FILTER (WHERE msg_clean IS NOT NULL) AS com_message,
    COUNT(*) FILTER (WHERE title_clean IS NOT NULL AND msg_clean IS NULL) AS so_title_recuperado,
    COUNT(*) FILTER (WHERE texto_completo ~ '[[:alnum:]]') AS com_texto_util,
    ROUND(100.0 * COUNT(*) FILTER (WHERE texto_completo ~ '[[:alnum:]]') / COUNT(*), 2) AS pct_cobertura_texto
FROM reviews_dedup
GROUP BY review_score
ORDER BY review_score;
