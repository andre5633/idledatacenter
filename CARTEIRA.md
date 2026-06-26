# Carteira — sistema de tokens + saque PIX

Sistema de recompensa **desacoplado** do jogo. O saldo do jogo (`dados`) é só
retenção/diversão; o dinheiro real vive na Carteira, em **tokens próprios**.

## Câmbio (fixo)

| Tokens   | Reais     |
|----------|-----------|
| 100      | R$ 0,01   |
| 10.000   | R$ 1,00   |
| 100.000  | R$ 10,00  ← saque mínimo |

`1 token = R$ 0,0001`. Definido em [carteira.gd](carteira.gd) (`TOKENS_POR_*`).

## Arquitetura (o que já existe)

| Arquivo | Papel |
|---------|-------|
| [carteira.gd](carteira.gd) | **Autoload `Carteira`**. Saldo em tokens, conversão, limite diário, histórico, fila de saque. Save próprio em `user://carteira_v1.json`. |
| [ad_service.gd](ad_service.gd) | **Autoload `AdService`**. Abstração de rewarded video. Stub funcional no editor; ponto de integração do AdMob real. |
| [tarefas.gd](tarefas.gd) | Catálogo de tarefas (`ad_video`, `offerwall`, `survey`). |
| [jogo.gd](jogo.gd) | Aba "Carteira" (UI: saldo, progresso, tarefas, saque PIX, histórico). |

O jogo (`dados`, prestígio, equipamentos) **não foi alterado** na lógica.

## Como testar agora (no editor)

1. Abrir o projeto no Godot 4.6 e rodar.
2. Aba **Carteira** → "Assistir vídeo premiado". O stub espera 2s e credita
   **500 tokens (R$ 0,05)**. Limite de 20/dia.
3. Acumule até R$ 10,00 → o botão **SACAR** habilita. Informe uma chave PIX
   e o saque é registrado localmente (`status: pendente`).

## Próximos passos (produção)

### 1. AdMob real (Android)
- Adicionar o plugin GDExtension (ex.: `poing-studios/godot-admob-android`).
- Em [ad_service.gd](ad_service.gd) `_mostrar_real()`: carregar o rewarded ad
  unit e conectar os callbacks do plugin aos sinais
  `ad_carregado / ad_recompensa / ad_fechado / ad_falhou`.
- O resto da economia (crédito, limite, UI) já funciona sem alteração.

### 2. Backend (FastAPI + PostgreSQL)
A carteira local precisa virar **autoridade no servidor** (senão é trivial fraudar).
- `POST /v1/eventos/ad` — servidor valida o callback **server-side** da rede
  (SSV — Server-Side Verification do AdMob) e credita tokens. **Nunca** confie
  só no cliente.
- `GET /v1/carteira` — saldo/histórico (fonte da verdade).
- `POST /v1/saques` — cria pedido na fila.
- A Carteira local vira cache da resposta do servidor.

### 3. Saque PIX (Celcoin)
- Fila de saques + worker que chama a API PIX da Celcoin.
- KYC leve + antifraude (device fingerprint, limite/IP, delay de 24h no 1º saque).
- Atualizar `status` do saque: `pendente → processando → pago/recusado`.

### 4. Offerwall / Pesquisas
- `offerwall`: SDK Tapjoy/IronSource (Android) → callback server-side credita tokens.
- `survey`: API Bitlabs/CPX → mesmo fluxo de callback validado no servidor.

## Regra de ouro
**Crédito de token sempre validado no servidor** (callback S2S da rede de ads),
nunca apenas no cliente. O cliente só *exibe* — o servidor *decide*.
