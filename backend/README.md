# Backend da Carteira (FastAPI)

Autoridade da carteira de tokens. O cliente Godot **exibe**; o servidor **decide**.
Câmbio: **100 tokens = R$ 0,01** (R$ 1 = 10.000 tokens; saque mín. = 100.000 tokens).

## Rodar (Windows / PowerShell)

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
copy .env.example .env        # edite SECRET_KEY (use chave longa, >= 32 bytes)
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --port 8000
```

- API:   http://127.0.0.1:8000
- Docs:  http://127.0.0.1:8000/docs  (Swagger — dá pra testar tudo no navegador)
- Teste: `.\.venv\Scripts\python.exe smoke_test.py`

## Endpoints

| Método | Rota | O que faz |
|--------|------|-----------|
| POST | `/v1/auth/device` | Login/cadastro por `device_id` → JWT |
| GET  | `/v1/carteira` | Saldo, totais, `pode_sacar`, chave PIX |
| GET  | `/v1/carteira/historico` | Últimas 100 transações |
| GET  | `/v1/tarefas` | Catálogo de tarefas |
| POST | `/v1/tarefas/ad/recompensa` | Credita tokens por anúncio (dev) |
| GET  | `/v1/tarefas/ssv/admob` | **501** — placeholder do AdMob SSV (produção) |
| POST | `/v1/saques` | Solicita saque PIX (debita, status `pendente`) |
| GET  | `/v1/saques` | Lista saques do usuário |

Todas (menos `/auth`) exigem header `Authorization: Bearer <token>`.

## Antifraude já ativo
- **Idempotência:** `reward_id` único → replay do mesmo anúncio é rejeitado.
- **Limite diário:** contado no servidor (não dá pra burlar no cliente).
- **Delay do 1º saque:** 24h após criar a conta.

## Pendências de produção
1. **AdMob SSV** (`/v1/tarefas/ssv/admob`): validar assinatura S2S e creditar pelo
   servidor — aposentar o endpoint `/ad/recompensa` baseado no cliente.
2. **PIX (Celcoin):** worker que consome saques `pendente` e paga via API PIX,
   atualizando `pendente → processando → pago/recusado`.
3. **Postgres + Alembic:** trocar SQLite e usar migrations no lugar de `create_all`.
4. **Mais antifraude:** device fingerprint, rate-limit por IP, verificação de KYC.
