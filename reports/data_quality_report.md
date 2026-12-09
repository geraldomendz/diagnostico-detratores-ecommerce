# Relatório de Qualidade de Dados (Camada RAW — Olist)

Gerado automaticamente a partir de `sql/02_data_quality.sql`.

## 1. Volumetria Geral (Camada RAW)

| tabela | linhas |
| --- | --- |
| raw.customers | 99,441 |
| raw.geolocation | 1,000,163 |
| raw.order_items | 112,650 |
| raw.order_payments | 103,886 |
| raw.order_reviews | 99,224 |
| raw.orders | 99,441 |
| raw.product_category_translation | 71 |
| raw.products | 32,951 |
| raw.sellers | 3,095 |

## 2. Duplicidade N:N em `order_reviews`

| total_linhas | review_ids_unicos | order_ids_unicos | pares_duplicados | pedidos_com_multiplos_reviews | reviews_em_multiplos_pedidos |
| --- | --- | --- | --- | --- | --- |
| 99,224 | 98,410 | 98,673 | 0 | 547 | 789 |

## 3. Risco de Fan-out (Multi-item, Multi-categoria, Multi-vendedor e Multi-pagamento)

| total_pedidos | pedidos_sem_itens | pedidos_sem_pagamento | pedidos_multi_item | pct_multi_item | pedidos_multi_categoria | pct_multi_categoria | pedidos_multi_vendedor | pct_multi_vendedor | pedidos_multi_pagamento |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 99,441 | 775 | 1 | 9,803 | 9.86 | 786 | 0.79 | 1,278 | 1.29 | 2,961 |

## 4. Anomalias de Datas e Status

| entregue_antes_compra | aprovado_antes_compra | cliente_antes_transportadora | delivered_sem_data_entrega | nao_delivered_com_data_entrega | delivered_sem_aprovacao |
| --- | --- | --- | --- | --- | --- |
| 0 | 0 | 23 | 8 | 6 | 14 |

## 5. Divergência Financeira (Pagamento vs. Itens + Frete)

| pedidos_com_itens_e_pagamento | divergencia_acima_1_real | pct_divergencia |
| --- | --- | --- |
| 98,665 | 249 | 0.25 |

## 6. Produtos sem Categoria e Variantes `_2`

| total_produtos | produtos_sem_categoria | categorias_distintas | categorias_sufixo_2 |
| --- | --- | --- | --- |
| 32,951 | 610 | 73 | 2 |

## 7. Série Temporal Mensal (Identificação de Meses Incompletos)

| ano_mes | qtd_pedidos | primeira_data | ultima_data |
| --- | --- | --- | --- |
| 2016-09 | 4 | 2016-09-04 | 2016-09-15 |
| 2016-10 | 324 | 2016-10-02 | 2016-10-22 |
| 2016-12 | 1 | 2016-12-23 | 2016-12-23 |
| 2017-01 | 800 | 2017-01-05 | 2017-01-31 |
| 2017-02 | 1,780 | 2017-02-01 | 2017-02-28 |
| 2017-03 | 2,682 | 2017-03-01 | 2017-03-31 |
| 2017-04 | 2,404 | 2017-04-01 | 2017-04-30 |
| 2017-05 | 3,700 | 2017-05-01 | 2017-05-31 |
| 2017-06 | 3,245 | 2017-06-01 | 2017-06-30 |
| 2017-07 | 4,026 | 2017-07-01 | 2017-07-31 |
| 2017-08 | 4,331 | 2017-08-01 | 2017-08-31 |
| 2017-09 | 4,285 | 2017-09-01 | 2017-09-30 |
| 2017-10 | 4,631 | 2017-10-01 | 2017-10-31 |
| 2017-11 | 7,544 | 2017-11-01 | 2017-11-30 |
| 2017-12 | 5,673 | 2017-12-01 | 2017-12-31 |
| 2018-01 | 7,269 | 2018-01-01 | 2018-01-31 |
| 2018-02 | 6,728 | 2018-02-01 | 2018-02-28 |
| 2018-03 | 7,211 | 2018-03-01 | 2018-03-31 |
| 2018-04 | 6,939 | 2018-04-01 | 2018-04-30 |
| 2018-05 | 6,873 | 2018-05-01 | 2018-05-31 |
| 2018-06 | 6,167 | 2018-06-01 | 2018-06-30 |
| 2018-07 | 6,292 | 2018-07-01 | 2018-07-31 |
| 2018-08 | 6,512 | 2018-08-01 | 2018-08-31 |
| 2018-09 | 16 | 2018-09-03 | 2018-09-29 |
| 2018-10 | 4 | 2018-10-01 | 2018-10-17 |

## 8. Cobertura de Texto em Reviews (`title + message`) por Nota

| review_score | reviews_unicos | com_message | so_title_recuperado | com_texto_util | pct_cobertura_texto |
| --- | --- | --- | --- | --- | --- |
| 1 | 11,282 | 8,641 | 82 | 8,717 | 77.26 |
| 2 | 3,114 | 2,118 | 20 | 2,137 | 68.63 |
| 3 | 8,097 | 3,529 | 86 | 3,606 | 44.54 |
| 4 | 19,007 | 5,938 | 300 | 6,204 | 32.64 |
| 5 | 56,910 | 20,433 | 1,233 | 21,587 | 37.93 |
