# Codebook de Rotulagem — Comentários Detratores (Notas 1 e 2)

Este documento define as regras objetivas de rotulagem manual (gabarito de validação `dev`/`test`) e de classificação via LLM para o universo de **detratores (notas 1 e 2 com texto útil)**.

> **Princípio de ouro:** rotular **estritamente pelo texto escrito pelo cliente** (sem olhar status logístico, atraso real ou categoria do produto). Isso evita vazamento de informação e permite medir genuinamente onde a percepção do cliente diverge dos dados logísticos.

---

## 1. Campos Rotulados

| Campo | Tipo | Valores Permitidos | Obrigatório no Gabarito Manual? |
| :--- | :--- | :--- | :--- |
| `tema_principal` | Enum (6 classes) | Ver Seção 2 | **Sim** (validado oficialmente) |
| `tema_secundario` | Enum ou vazio | Mesmas 6 classes ou vazio (`null`) | Opcional (usado em comentários multi-tema) |
| `cita_atraso` | Booleano | `true` \| `false` | **Sim** (validado oficialmente) |
| `sentimento` | Enum (3 classes) | `negativo` \| `neutro_misto` \| `positivo` | Opcional / preenchido na rotulagem |

---

## 2. Taxonomia Fechada — 6 Temas (`tema_principal` e `tema_secundario`)

### 1. `nao_entregue_ou_cancelado`
O cliente afirma que **não recebeu o pedido** até o momento da avaliação, houve **extravio**, entrega em endereço errado/para desconhecido, **devolução aos Correios/remetente sem entrega**, ou **cancelamento/reembolso** sem receber a mercadoria.
- **Inclui:** *"Ainda não recebi o produto"*, *"Consta como entregue mas não recebi"*, *"O pedido foi cancelado sem explicação"*, *"Aguardando reembolso de produto que nunca chegou"*, *"Tive que retirar nos Correios e voltou"*.
- **Não inclui:** o cliente já recebeu o produto, mas ele veio **incompleto** (faltou 1 de 2 unidades ou acessório → usar `produto_errado_ou_incompleto`) ou recebeu com atraso (→ usar `atraso_entrega`).

### 2. `produto_defeituoso_ou_qualidade`
O produto chegou, mas está **quebrado, avariado, com defeito de funcionamento, vencido, falsificado/réplica ou com qualidade/material muito inferior** ao anunciado (incluindo embalagem violada que danificou o item).
- **Inclui:** *"Veio quebrado"*, *"Não funciona / não liga"*, *"Material péssimo, rasgou no primeiro uso"*, *"Produto falsificado / não é original"*, *"Chegou arranhado / amassado"*.
- **Não inclui:** o item funciona normalmente, mas é de **cor, modelo, tamanho, voltagem ou quantidade diferente** do pedido (→ `produto_errado_ou_incompleto`).

### 3. `produto_errado_ou_incompleto`
O cliente recebeu algo, mas o item está **divergente do comprado** (cor, modelo, tamanho, marca, voltagem errada ou produto completamente trocado) **ou faltou parte do pedido** (comprou 2 e veio 1, faltou peça/acessório/manual essencial).
- **Inclui:** *"Comprei 2 unidades e só veio 1"*, *"Pedi preto e veio branco"*, *"Pedi 110v e veio 220v"*, *"Enviaram outro produto no lugar"*, *"Faltou o carregador / faltou uma peça"*.
- **Regra importante:** *"comprei 3 itens e só chegou 1 (os outros 2 não chegaram)"* → classificar como **`produto_errado_ou_incompleto`** (pedido chegou incompleto), não como `nao_entregue_ou_cancelado` (reservado para nada entregue ou cancelado).

### 4. `atraso_entrega`
O cliente recebeu o produto (ou fala especificamente da **demora / atraso na entrega / prazo estourado / demora para postar**) **sem afirmar que o pedido nunca chegou ou foi cancelado**.
- **Inclui:** *"Chegou com 15 dias de atraso"*, *"Demorou demais para entregar"*, *"Entrega muito lenta"*, *"Demoraram muito para postar nos Correios"*, *"Prazo absurdo, chegou depois do evento"*.
- **Atenção:** se o cliente diz *"Até hoje não recebi, já passou do prazo"*, o `tema_principal` é **`nao_entregue_ou_cancelado`** (prioridade 1), `tema_secundario` pode ser `atraso_entrega`, e **`cita_atraso = true`**.

### 5. `atendimento_ou_frete_preco`
A reclamação principal é sobre **atendimento/suporte/comunicação** (falta de resposta, dificuldade de troca/devolução sem citar defeito como foco, nota fiscal ausente/errada, grosseria), **valor abusivo de frete**, **preço/cobrança duplicada** ou problema no **site/pagamento**.
- **Inclui:** *"Frete mais caro que o produto"*, *"Tentei contato várias vezes e ninguém responde"*, *"Não enviaram a nota fiscal"*, *"Cobraram duas vezes no cartão"*, *"Tive que ir buscar nos Correios pagando frete caro"*.

### 6. `outro_ou_sem_detalhe`
Reclamação **genérica sem causa específica identificável**, elogio/texto positivo por erro na nota, comentário incoerente/cortado ou tema fora das 5 classes acima.
- **Inclui:** *"Péssimo"*, *"Não recomendo"*, *"Nunca mais compro"*, *"Horrível"*, *"Ótimo produto, chegou rápido!"* *(nota 1–2 dada por engano — aqui `sentimento = positivo`)*, *"Ok"*.

---

## 3. Regra Determinística de Desempate (Comentários Multi-Tema)

Quando um comentário traz **mais de um problema explícito**, siga rigorosamente esta **ordem de prioridade** para escolher o `tema_principal` (colocando a segunda causa mais relevante em `tema_secundario`):

1. **`nao_entregue_ou_cancelado`** *(mais severo: cliente ficou sem o pedido)*
2. **`produto_defeituoso_ou_qualidade`** *(item inutilizável / danificado / falsificado)*
3. **`produto_errado_ou_incompleto`** *(divergência do pedido ou falta de item/peça)*
4. **`atraso_entrega`** *(demora/atraso na entrega de pedido recebido)*
5. **`atendimento_ou_frete_preco`** *(suporte, NF, frete, cobrança)*
6. **`outro_ou_sem_detalhe`** *(apenas quando nenhuma das 5 causas acima aparece)*

### Exemplos de desempate
| Comentário | `tema_principal` | `tema_secundario` | `cita_atraso` | `sentimento` |
| :--- | :--- | :--- | :--- | :--- |
| *"Ainda não recebi o produto, já passou 10 dias do prazo!"* | `nao_entregue_ou_cancelado` | `atraso_entrega` | `true` | `negativo` |
| *"Demorou 1 mês para chegar e ainda veio quebrado."* | `produto_defeituoso_ou_qualidade` | `atraso_entrega` | `true` | `negativo` |
| *"Comprei 2 unidades, chegou no prazo mas só veio 1."* | `produto_errado_ou_incompleto` | *(vazio)* | `false` | `negativo` |
| *"Chegou atrasado e o atendimento não responde meus e-mails."* | `atraso_entrega` | `atendimento_ou_frete_preco` | `true` | `negativo` |
| *"Produto excelente, entrega super rápida!"* *(nota 1)* | `outro_ou_sem_detalhe` | *(vazio)* | `false` | `positivo` |
| *"Não gostei, péssimo."* | `outro_ou_sem_detalhe` | *(vazio)* | `false` | `negativo` |

---

## 4. Regras para `cita_atraso` (`true` | `false`)

Marque **`cita_atraso = true`** sempre que o texto mencionar **qualquer percepção de demora ou atraso**, independentemente de qual seja o `tema_principal`:
- Menção explícita a *atraso, atrasado, fora do prazo, passou do prazo, venceu o prazo, demorou, demora, lento, levou muito tempo, era pra chegar dia X e não chegou*.
- **Atenção:** *"Ainda não recebi"* **sem** mencionar prazo/demora → `cita_atraso = false` (o cliente só relatou não recebimento). Já *"Ainda não recebi e o prazo já venceu"* ou *"Comprei há 1 mês e nada"* → `cita_atraso = true`.
- *"Chegou no prazo, mas veio quebrado"* ou *"Entrega rápida, porém produto errado"* → `cita_atraso = false` (o cliente elogiou o prazo!).

---

## 5. Regras para `sentimento`

- **`negativo`**: reclamação, insatisfação, frustração ou relato de problema sem elogio dominante (maioria absoluta das notas 1–2).
- **`neutro_misto`**: mistura elogio relevante com crítica clara (*"O produto é bonito, mas demorou demais"*), ou relato estritamente factual/neutro (*"Recebi hoje"*, *"Ok"*).
- **`positivo`**: elogio claro sem reclamação (*"Adorei, chegou antes do prazo!"* — indica provável erro do cliente ao selecionar nota 1 ou 2).

---

## 6. Protocolo de Validação (Sem Vazamento)

1. **Amostra estratificada (`n = 200`):** sorteada proporcionalmente por `(review_score, status_logistico_ref)` a partir dos `10.854` reviews detratores únicos com texto útil (`seed = 42`), já com **mascaramento de PII aplicado**.
2. **Separação fixa:**
   - **`dev` (`n = 50`):** usado para calibração de prompt (máximo 2–3 iterações versionadas em `prompts/`).
   - **`test` (`n = 150`):** **intocado** até a medição oficial final (Baseline Regex vs. LLM).
3. **Consistência interna (Intra-annotator agreement):** após ~2 dias, re-rotular **30 comentários às cegas** (sem consultar os rótulos originais) e calcular o **Kappa de Cohen** para `tema_principal` e `cita_atraso`.
