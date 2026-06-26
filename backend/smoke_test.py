"""Smoke test do backend da Carteira — roda a API in-process (TestClient).

Valida: auth por device, credito idempotente, limite diario, regras de saque
(min, delay 24h do 1o saque, debito) e listagem.

Uso:  .venv\Scripts\python.exe smoke_test.py
"""
import os
import tempfile
from datetime import datetime, timezone, timedelta

# Configura ANTES de importar a app (config le o ambiente no import).
_db = os.path.join(tempfile.gettempdir(), "carteira_smoke.db")
if os.path.exists(_db):
    os.remove(_db)
os.environ["DATABASE_URL"] = f"sqlite:///{_db}"
os.environ["SECRET_KEY"] = "smoke-test-key"
os.environ["PRIMEIRO_SAQUE_DELAY_HORAS"] = "24"

from fastapi.testclient import TestClient          # noqa: E402
from app.main import app                           # noqa: E402
from app.database import SessionLocal              # noqa: E402
from app import models                             # noqa: E402

client = TestClient(app)
falhas = []


def checa(cond, msg):
    print(("  OK   " if cond else "  FALHA") + " | " + msg)
    if not cond:
        falhas.append(msg)


print("\n== 1. Login por device ==")
r = client.post("/v1/auth/device", json={"device_id": "dev-abc-123"})
checa(r.status_code == 200, f"login retorna 200 (got {r.status_code})")
token = r.json()["access_token"]
H = {"Authorization": f"Bearer {token}"}

print("\n== 2. Carteira inicial zerada ==")
r = client.get("/v1/carteira", headers=H)
checa(r.json()["tokens"] == 0, "saldo inicial = 0 tokens")

print("\n== 3. Credito de anuncio ==")
r = client.post("/v1/tarefas/ad/recompensa", headers=H,
                json={"task_id": "ad_video", "reward_id": "r1"})
checa(r.status_code == 200 and r.json()["tokens"] == 500, "1o anuncio credita 500 tokens")

print("\n== 4. Idempotencia (replay do mesmo reward_id) ==")
r = client.post("/v1/tarefas/ad/recompensa", headers=H,
                json={"task_id": "ad_video", "reward_id": "r1"})
checa(r.status_code == 400, f"replay rejeitado (got {r.status_code}: {r.json().get('detail')})")
r = client.get("/v1/carteira", headers=H)
checa(r.json()["tokens"] == 500, "saldo continua 500 apos replay")

print("\n== 5. Limite diario (20/dia) ==")
for i in range(2, 21):           # r2..r20 -> total 20 anuncios
    client.post("/v1/tarefas/ad/recompensa", headers=H,
                json={"task_id": "ad_video", "reward_id": f"r{i}"})
r = client.get("/v1/carteira", headers=H)
checa(r.json()["tokens"] == 10000, f"20 anuncios = 10000 tokens (got {r.json()['tokens']})")
r = client.post("/v1/tarefas/ad/recompensa", headers=H,
                json={"task_id": "ad_video", "reward_id": "r21"})
checa(r.status_code == 400, f"21o anuncio bloqueado pelo limite (got {r.status_code})")

print("\n== 6. Saque abaixo do minimo ==")
r = client.post("/v1/saques", headers=H, json={"pix_key": "andre@pix.com"})
checa(r.status_code == 400, f"saque com R$1 rejeitado (got {r.status_code}: {r.json().get('detail')})")

print("\n== 7. Seed 100k tokens + delay do 1o saque (conta nova) ==")
db = SessionLocal()
u = db.query(models.User).filter_by(device_id="dev-abc-123").first()
u.tokens = 100000
db.commit()
db.close()
r = client.post("/v1/saques", headers=H, json={"pix_key": "andre@pix.com"})
checa(r.status_code == 400 and "24h" in r.json().get("detail", ""),
      f"1o saque bloqueado por conta < 24h (got {r.status_code}: {r.json().get('detail')})")

print("\n== 8. Conta com mais de 24h -> saque aprovado ==")
db = SessionLocal()
u = db.query(models.User).filter_by(device_id="dev-abc-123").first()
u.created_at = datetime.now(timezone.utc) - timedelta(days=2)
db.commit()
db.close()
r = client.post("/v1/saques", headers=H, json={"pix_key": "andre@pix.com"})
ok = r.status_code == 200 and abs(r.json()["valor_reais"] - 10.0) < 1e-6
checa(ok, f"saque de R$10,00 criado (got {r.status_code}: {r.json()})")
checa(r.json().get("status") == "pendente", "status do saque = pendente")
r = client.get("/v1/carteira", headers=H)
checa(r.json()["tokens"] == 0, "saldo zerado apos saque")
checa(r.json()["total_sacado"] == 100000, "total_sacado = 100000")

print("\n== 9. Listagem de saques ==")
r = client.get("/v1/saques", headers=H)
checa(r.status_code == 200 and len(r.json()) == 1, "1 saque na lista")

print("\n" + ("=" * 48))
if falhas:
    print(f"RESULTADO: {len(falhas)} FALHA(S)")
    for f in falhas:
        print("  - " + f)
    raise SystemExit(1)
print("RESULTADO: TODOS OS TESTES PASSARAM")
