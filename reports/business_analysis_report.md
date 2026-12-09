# Análises SQL de Negócio — Parte 1 (Perguntas 1, 2 e Viés de Resposta)

Gerado automaticamente a partir de `sql/04_business_analysis.sql`.

> **Nota metodológica:** todas as relações abaixo descrevem **associação observacional**, não causalidade. Na Parte 2 (Dia 10), serão incorporados os temas classificados via LLM validada e a Matriz de Priorização 2×2 final.

## 1. Pergunta 1A — Detratores (1–2), Passivos (3) e GMV por Status Logístico

| status_logistico | pedidos | pct_pedidos | avaliados | detratores | pct_detratores | share_detratores | pct_passivos | nota_media | gmv_total | gmv_detratores |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Entregue no prazo | 89,936 | 90.44 | 89,443 | 8,290 | 9.27 | 57.19 | 8.07 | 4.29 | 14267502.70 | 1581381.42 |
| Entregue com atraso | 6,534 | 6.57 | 6,381 | 3,982 | 62.40 | 27.47 | 10.88 | 2.27 | 1150892.13 | 720782.68 |
| Não entregue / Em aberto | 1,737 | 1.75 | 1,649 | 1,253 | 75.99 | 8.64 | 8.13 | 1.81 | 317132.20 | 238282.82 |
| Cancelado / Indisponível | 1,234 | 1.24 | 1,200 | 970 | 80.83 | 6.69 | 6.92 | 1.66 | 108026.21 | 90084.83 |

## 2. Pergunta 1B — Curva de Detratores por Faixa de Dias de Atraso

| faixa_atraso | pedidos | avaliados | detratores | pct_detratores | pct_passivos | nota_media | media_dias_atraso |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Entregue no prazo | 89,936 | 89,443 | 8,290 | 9.27 | 8.07 | 4.29 | -13.5 |
| Atraso 1–3 dias | 1,870 | 1,852 | 595 | 32.13 | 14.69 | 3.29 | 1.8 |
| Atraso 4–7 dias | 1,802 | 1,748 | 1,182 | 67.62 | 9.84 | 2.10 | 5.5 |
| Atraso 8–15 dias | 1,637 | 1,601 | 1,281 | 80.01 | 9.06 | 1.67 | 11.0 |
| Atraso 16+ dias | 1,225 | 1,180 | 924 | 78.31 | 8.90 | 1.73 | 31.0 |
| Não entregue / Em aberto | 1,737 | 1,649 | 1,253 | 75.99 | 8.13 | 1.81 | NULL |
| Cancelado / Indisponível | 1,234 | 1,200 | 970 | 80.83 | 6.92 | 1.66 | NULL |

## 3. Série Mensal Limpa (`2017-01` a `2018-08` — 20 Meses Completos)

| ano_mes | pedidos | avaliados | pct_atraso | pct_nao_entregue_canc | detratores | pct_detratores | nota_media | gmv_detratores |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2017-01 | 800 | 790 | 2.75 | 6.25 | 123 | 15.57 | 4.06 | 24309.39 |
| 2017-02 | 1,780 | 1,768 | 2.75 | 7.13 | 286 | 16.18 | 4.02 | 41562.59 |
| 2017-03 | 2,682 | 2,661 | 4.33 | 5.07 | 377 | 14.17 | 4.07 | 57216.14 |
| 2017-04 | 2,404 | 2,387 | 6.28 | 4.20 | 368 | 15.42 | 4.05 | 72142.93 |
| 2017-05 | 3,700 | 3,666 | 2.86 | 4.19 | 468 | 12.77 | 4.14 | 74550.15 |
| 2017-06 | 3,245 | 3,218 | 2.93 | 3.39 | 410 | 12.74 | 4.15 | 78689.15 |
| 2017-07 | 4,026 | 3,990 | 2.68 | 3.83 | 489 | 12.26 | 4.17 | 78736.16 |
| 2017-08 | 4,331 | 4,298 | 2.82 | 3.19 | 488 | 11.35 | 4.24 | 85331.68 |
| 2017-09 | 4,285 | 4,251 | 4.25 | 3.15 | 528 | 12.42 | 4.19 | 106514.04 |
| 2017-10 | 4,631 | 4,593 | 4.04 | 3.30 | 608 | 13.24 | 4.12 | 108727.44 |
| 2017-11 | 7,544 | 7,480 | 11.98 | 3.39 | 1,404 | 18.77 | 3.91 | 238661.05 |
| 2017-12 | 5,673 | 5,612 | 7.24 | 2.82 | 920 | 16.39 | 4.02 | 170052.13 |
| 2018-01 | 7,269 | 7,201 | 5.54 | 2.75 | 1,117 | 15.51 | 4.04 | 212985.26 |
| 2018-02 | 6,728 | 6,672 | 13.76 | 2.57 | 1,394 | 20.89 | 3.83 | 230843.62 |
| 2018-03 | 7,211 | 7,148 | 18.42 | 2.88 | 1,630 | 22.80 | 3.75 | 305215.27 |
| 2018-04 | 6,939 | 6,883 | 4.41 | 2.03 | 894 | 12.99 | 4.16 | 174866.92 |
| 2018-05 | 6,873 | 6,839 | 6.45 | 1.80 | 814 | 11.90 | 4.19 | 156536.61 |
| 2018-06 | 6,167 | 6,141 | 1.15 | 1.15 | 662 | 10.78 | 4.28 | 126860.07 |
| 2018-07 | 6,292 | 6,247 | 3.31 | 2.16 | 694 | 11.11 | 4.26 | 149892.51 |
| 2018-08 | 6,512 | 6,485 | 6.04 | 2.47 | 709 | 10.93 | 4.26 | 121087.67 |

## 4. Pergunta 2A — Associação com Frete (% sobre Valor dos Produtos)

| faixa_frete | avaliados | ticket_medio_prod | frete_medio | pct_atraso | pct_detratores_geral | pct_detratores_no_prazo |
| --- | --- | --- | --- | --- | --- | --- |
| 1. Até 10% | 15,589 | 368.42 | 19.82 | 6.58 | 14.27 | 8.75 |
| 2. 10% a 20% | 28,084 | 143.83 | 20.79 | 6.27 | 13.71 | 8.97 |
| 3. 20% a 35% | 26,387 | 89.52 | 23.43 | 6.47 | 14.06 | 9.33 |
| 4. 35% a 50% | 12,358 | 62.32 | 25.61 | 6.59 | 14.56 | 9.81 |
| 5. Acima de 50% | 15,499 | 35.61 | 26.15 | 6.91 | 14.92 | 9.80 |

## 5. Pergunta 2B — Associação com Prazo Estimado de Entrega (em Dias)

| faixa_prazo_estimado | avaliados | media_prazo_real | pct_atraso | pct_detratores_geral | pct_detratores_no_prazo |
| --- | --- | --- | --- | --- | --- |
| 1. Até 10 dias | 4,047 | 4.7 | 10.01 | 11.59 | 5.98 |
| 2. 11 a 20 dias | 27,298 | 8.2 | 5.75 | 12.92 | 8.11 |
| 3. 21 a 30 dias | 46,921 | 13.5 | 7.35 | 15.23 | 9.26 |
| 4. 31 a 45 dias | 18,434 | 17.1 | 5.02 | 16.14 | 11.13 |
| 5. Acima de 45 dias | 1,973 | 20.0 | 1.62 | 19.16 | 14.29 |

## 6. Pergunta 2C — Associação com Meio de Pagamento e Parcelamento

| perfil_pagamento | avaliados | ticket_medio_gmv | pct_atraso | pct_detratores_geral | pct_detratores_no_prazo |
| --- | --- | --- | --- | --- | --- |
| 0. Não-cartão (boleto) | 19,636 | 143.17 | 6.99 | 14.41 | 9.22 |
| 0. Não-cartão (debit_card) | 1,521 | 141.09 | 5.06 | 13.02 | 8.57 |
| 0. Não-cartão (not_defined) | 3 | 0.00 | 0.00 | 66.67 | NULL |
| 0. Não-cartão (voucher) | 3,161 | 112.09 | 5.66 | 16.70 | 10.06 |
| 1. Cartão 1x | 23,818 | 99.98 | 5.73 | 13.03 | 7.97 |
| 2. Cartão 2–3x | 22,458 | 134.75 | 6.54 | 14.58 | 9.13 |
| 3. Cartão 4–6x | 16,032 | 181.33 | 6.66 | 15.28 | 9.69 |
| 4. Cartão 7–10x | 11,708 | 332.28 | 7.06 | 17.41 | 11.48 |
| 5. Cartão 11+x | 336 | 341.31 | 8.33 | 21.43 | 13.51 |

## 7. Pergunta 2D — Diagnóstico por Estado (UF, `n >= 100` avaliados)

| uf | avaliados | detratores | pct_atraso | media_prazo_est | media_prazo_real | pct_detratores | pp_vs_media | detratores_em_excesso | gmv_detratores |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| RJ | 12,687 | 2,625 | 11.63 | 27.0 | 15.2 | 20.69 | 6.00 | 761 | 478059.54 |
| BA | 3,340 | 631 | 11.72 | 30.0 | 19.3 | 18.89 | 4.20 | 140 | 130728.93 |
| CE | 1,326 | 261 | 13.17 | 31.9 | 21.2 | 19.68 | 4.99 | 66 | 59976.87 |
| MA | 742 | 162 | 16.73 | 31.1 | 21.5 | 21.83 | 7.14 | 53 | 39197.75 |
| PA | 962 | 188 | 10.87 | 37.8 | 23.7 | 19.54 | 4.85 | 47 | 46816.16 |
| AL | 410 | 98 | 20.58 | 33.2 | 24.5 | 23.90 | 9.21 | 38 | 20814.72 |
| PE | 1,635 | 274 | 9.26 | 31.8 | 18.4 | 16.76 | 2.07 | 34 | 62962.78 |
| SE | 349 | 76 | 14.57 | 31.4 | 21.5 | 21.78 | 7.09 | 25 | 19618.73 |
| PI | 490 | 90 | 13.33 | 30.8 | 19.4 | 18.37 | 3.68 | 18 | 20921.90 |
| PB | 530 | 88 | 10.07 | 33.6 | 20.4 | 16.60 | 1.91 | 10 | 18204.17 |
| DF | 2,128 | 321 | 5.51 | 25.1 | 12.9 | 15.08 | 0.39 | 8 | 58843.68 |
| ES | 2,006 | 300 | 10.53 | 26.3 | 15.7 | 14.96 | 0.27 | 5 | 57752.86 |
| GO | 2,007 | 297 | 6.34 | 27.7 | 15.5 | 14.80 | 0.11 | 2 | 61921.67 |
| RO | 252 | 39 | 2.77 | 39.4 | 19.3 | 15.48 | 0.79 | 2 | 9149.85 |
| SP | 41,472 | 5,242 | 4.36 | 19.8 | 8.7 | 12.64 | -2.05 | 0 | 825746.02 |

## 8. Pergunta 2E — Top 15 Categorias Críticas (`fato_itens_pedidos`, `n >= 100` pedidos)

| categoria | pedidos_avaliados | pedidos_detratores | pct_atraso | pct_detratores | pp_vs_media | detratores_em_excesso | gmv_detratores |
| --- | --- | --- | --- | --- | --- | --- | --- |
| cama_mesa_banho | 9,313 | 1,563 | 7.32 | 16.78 | 2.09 | 195 | 229831.66 |
| moveis_decoracao | 6,398 | 1,067 | 6.96 | 16.68 | 1.99 | 127 | 177836.12 |
| moveis_escritorio | 1,263 | 286 | 7.93 | 22.64 | 7.95 | 100 | 86990.63 |
| informatica_acessorios | 6,649 | 1,070 | 6.23 | 16.09 | 1.40 | 93 | 202192.29 |
| sem_categoria | 1,439 | 290 | 6.96 | 20.15 | 5.46 | 79 | 43907.10 |
| bebes | 2,861 | 458 | 7.83 | 16.01 | 1.32 | 38 | 106253.89 |
| telefonia | 4,168 | 645 | 6.93 | 15.48 | 0.79 | 33 | 70625.73 |
| relogios_presentes | 5,576 | 848 | 7.22 | 15.21 | 0.52 | 29 | 201691.80 |
| audio | 347 | 76 | 11.71 | 21.90 | 7.21 | 25 | 10337.56 |
| casa_conforto | 418 | 81 | 9.50 | 19.38 | 4.69 | 20 | 13224.71 |
| casa_construcao | 487 | 86 | 5.92 | 17.66 | 2.97 | 14 | 17905.52 |
| fashion_roupa_masculina | 111 | 29 | 4.46 | 26.13 | 11.44 | 13 | 3532.60 |
| construcao_ferramentas_seguranca | 166 | 34 | 2.40 | 20.48 | 5.79 | 10 | 8393.75 |
| telefonia_fixa | 214 | 40 | 4.61 | 18.69 | 4.00 | 9 | 36333.59 |
| climatizacao | 249 | 41 | 3.95 | 16.47 | 1.78 | 4 | 10915.18 |

## 9. Pergunta 2F — Top 15 Vendedores Críticos (`fato_itens_pedidos`, `n >= 30` pedidos)

| seller_id_curto | seller_state | pedidos_avaliados | pedidos_detratores | pct_atraso | pct_detratores | pp_vs_media | detratores_em_excesso | gmv_detratores |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 7c67e1448b | SP | 976 | 251 | 9.06 | 25.72 | 11.03 | 108 | 70322.08 |
| 4a3ca9315b | SP | 1,785 | 342 | 9.52 | 19.16 | 4.47 | 80 | 46953.19 |
| 2eb70248d6 | SP | 198 | 99 | 10.40 | 50.00 | 35.31 | 70 | 20806.04 |
| 1ca7077d89 | SP | 114 | 70 | 15.65 | 61.40 | 46.71 | 53 | 10485.45 |
| 6560211a19 | SP | 1,838 | 319 | 5.18 | 17.36 | 2.67 | 49 | 27400.36 |
| 1835b56ce7 | SP | 420 | 103 | 10.17 | 24.52 | 9.83 | 41 | 9259.79 |
| 88460e8ebd | PR | 247 | 77 | 16.94 | 31.17 | 16.48 | 41 | 13854.19 |
| cca3071e3e | SP | 700 | 141 | 4.78 | 20.14 | 5.45 | 38 | 16459.38 |
| 897060da8b | SP | 314 | 81 | 10.09 | 25.80 | 11.11 | 35 | 9388.05 |
| d2374cbcbb | SP | 518 | 106 | 5.15 | 20.46 | 5.77 | 30 | 7748.16 |
| 7040e82f89 | SP | 210 | 57 | 7.55 | 27.14 | 12.45 | 26 | 3846.23 |
| a49928bcdf | SP | 98 | 40 | 21.43 | 40.82 | 26.13 | 26 | 4642.19 |
| 1025f0e2d4 | SP | 907 | 158 | 7.87 | 17.42 | 2.73 | 25 | 32858.65 |
| 855668e097 | SP | 307 | 70 | 12.18 | 22.80 | 8.11 | 25 | 9785.89 |
| 710e3548e0 | PR | 135 | 44 | 3.68 | 32.59 | 17.90 | 24 | 7854.16 |

## 10. Checagem de Viés de Resposta A — Taxa de Comentário por Status Logístico

| status_logistico | avaliados | com_texto_geral | pct_texto_geral | detratores | detratores_com_texto | pct_texto_entre_detratores |
| --- | --- | --- | --- | --- | --- | --- |
| Entregue no prazo | 89,443 | 36,628 | 40.95 | 8,290 | 6,541 | 78.90 |
| Entregue com atraso | 6,381 | 3,830 | 60.02 | 3,982 | 2,777 | 69.74 |
| Não entregue / Em aberto | 1,649 | 1,072 | 65.01 | 1,253 | 897 | 71.59 |
| Cancelado / Indisponível | 1,200 | 828 | 69.00 | 970 | 722 | 74.43 |

## 11. Checagem de Viés de Resposta B — Taxa de Comentário por Nota (1 vs. 2) e Status Logístico

| status_logistico | review_score | pedidos_avaliados | com_texto_util | pct_com_texto |
| --- | --- | --- | --- | --- |
| Cancelado / Indisponível | 1 | 883 | 657 | 74.41 |
| Cancelado / Indisponível | 2 | 87 | 65 | 74.71 |
| Entregue com atraso | 1 | 3,432 | 2,430 | 70.80 |
| Entregue com atraso | 2 | 550 | 347 | 63.09 |
| Entregue no prazo | 1 | 5,921 | 4,888 | 82.55 |
| Entregue no prazo | 2 | 2,369 | 1,653 | 69.78 |
| Não entregue / Em aberto | 1 | 1,130 | 810 | 71.68 |
| Não entregue / Em aberto | 2 | 123 | 87 | 70.73 |
