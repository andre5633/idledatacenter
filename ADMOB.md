# AdMob real + teste no celular (B1)

O **código** já está pronto e testado:
- Backend valida a assinatura do AdMob (SSV) e credita server-side — `ssv_test.py` passa.
- Cliente Godot tem o template do plugin e manda `user_id`/`custom_data` pro SSV.

Falta o que depende de você (conta, plugin, build). Siga na ordem.

---

## Visão do fluxo real
```
Celular vê anúncio  ──►  AdMob (Google)
                           │ chama assinado (SSV)
                           ▼
              SEU backend /v1/tarefas/ssv/admob  ──► credita tokens
                           ▲
Celular re-sincroniza ─────┘  (GET /v1/carteira)
```
O celular **nunca** credita dinheiro — quem credita é o servidor, só depois de
validar a assinatura do Google. É isso que torna o "teste real" seguro.

---

## Passo 1 — Conta AdMob + IDs
1. Crie conta em https://admob.google.com (grátis).
2. **Add app** → Android → pegue o **App ID** (`ca-app-pub-XXXX~YYYY`).
3. **Add ad unit** → **Rewarded** → pegue o **Ad Unit ID** (`ca-app-pub-XXXX/ZZZZ`).
4. **Durante o dev, NÃO precisa dos IDs reais** — o código já usa o **ad unit de
   teste do Google**. Troca pelos seus só na hora de publicar.

## Passo 2 — Configurar o SSV no AdMob
No ad unit → **Server-side verification** → **Callback URL**:
```
https://SEU_BACKEND/v1/tarefas/ssv/admob
```
⚠️ Tem que ser **URL pública HTTPS** — o Google não alcança `127.0.0.1`.
Para testar agora sem VPS, suba um túnel (escolha um):
```
# Cloudflare (grátis, sem cadastro):
cloudflared tunnel --url http://localhost:8000
# ou ngrok:
ngrok http 8000
```
Use a URL que o túnel te der como `SEU_BACKEND`. (Em produção vira o domínio da VPS.)

## Passo 3 — Ambiente de build Android (Godot)
1. Instale **JDK 17** e o **Android SDK** (via Android Studio ou o gerenciador do Godot).
2. No Godot: **Editor → Manage Export Templates** → baixe os templates 4.6.
3. **Project → Export → Add → Android**. Configure o caminho do SDK e um
   **debug keystore** (o Godot gera um pra debug).

## Passo 4 — Instalar o plugin AdMob
1. Baixe o release do **poing-studios/godot-admob-plugin** compatível com Godot 4.6:
   https://github.com/Poing-Studios/godot-admob-plugin/releases
2. Extraia em `res://addons/admob/` e ative em **Project → Plugins**.
3. Coloque seu **App ID** do AdMob na config do plugin (ele injeta no AndroidManifest).

## Passo 5 — Ligar o código real
Em [ad_service.gd](ad_service.gd):
1. Troque `const USAR_ADMOB_REAL := false` para `true`.
2. **Descomente** o template dentro de `_mostrar_real()` e ajuste os nomes das
   classes conforme a versão do plugin (`RewardedAdLoader`, `RewardedAd`,
   `ServerSideVerificationOptions`, `FullScreenContentCallback`...).
3. Inicialize o SDK uma vez — no `_ready()` do AdService:
   ```gdscript
   if usando_real():
       MobileAds.initialize()
   ```
4. Em [api.gd](api.gd), troque `BASE_URL` para a URL pública do Passo 2.

## Passo 6 — Buildar e testar
1. **Project → Export → Export Project** (gera o `.apk`), ou rode com
   *one-click deploy* no celular conectado via USB (depuração USB ligada).
2. No app: aba **Carteira → Assistir vídeo premiado**.
3. Esperado: anúncio de teste do Google aparece → ao terminar, o **AdMob chama
   seu SSV** → backend credita → o app re-sincroniza e o saldo sobe.
4. Confira no backend: `GET /v1/carteira` ou olhe a tabela `ad_rewards`.

---

## Checklist de "deu certo"
- [ ] Túnel/VPS expõe `/v1/tarefas/ssv/admob` em HTTPS público.
- [ ] Callback URL salvo no ad unit do AdMob.
- [ ] APK instala e o anúncio de teste aparece.
- [ ] Após o anúncio, `ad_rewards` ganha uma linha e o saldo sobe.
- [ ] Repetir o mesmo anúncio não duplica (idempotência por `transaction_id`).

## Quando trocar pra produção
- IDs de teste → seus IDs reais (App ID + Ad Unit ID).
- Túnel → **VPS com domínio + HTTPS** (próximo passo).
- `SECRET_KEY` forte no `.env`, Postgres no lugar do SQLite.
