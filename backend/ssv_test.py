"""Testa o endpoint AdMob SSV simulando o Google: gera um par de chaves EC,
assina um callback e confirma verificacao, credito, idempotencia e rejeicao.

Uso:  .venv\Scripts\python.exe ssv_test.py
"""
import os
import base64
import tempfile

_db = os.path.join(tempfile.gettempdir(), "carteira_ssv.db")
if os.path.exists(_db):
    os.remove(_db)
os.environ["DATABASE_URL"] = f"sqlite:///{_db}"
os.environ["SECRET_KEY"] = "ssv-test-key-0123456789abcdef"

from cryptography.hazmat.primitives import hashes               # noqa: E402
from cryptography.hazmat.primitives.asymmetric import ec        # noqa: E402
from fastapi.testclient import TestClient                       # noqa: E402

from app.main import app                                        # noqa: E402
from app import ssv                                             # noqa: E402

client = TestClient(app)
falhas = []


def checa(cond, msg):
    print(("  OK   " if cond else "  FALHA") + " | " + msg)
    if not cond:
        falhas.append(msg)


# Chave de teste registrada como se fosse a do Google.
_key = ec.generate_private_key(ec.SECP256R1())
ssv.registrar_chave_teste("testkey-1", _key.public_key())


def assina_e_chama(content: str, key_id: str = "testkey-1", corromper=False):
    sig = _key.sign(content.encode(), ec.ECDSA(hashes.SHA256()))
    sig_b64 = base64.urlsafe_b64encode(sig).decode().rstrip("=")
    if corromper:
        sig_b64 = sig_b64[:-4] + ("AAAA" if not sig_b64.endswith("AAAA") else "BBBB")
    url = f"/v1/tarefas/ssv/admob?{content}&signature={sig_b64}&key_id={key_id}"
    return client.get(url)


print("\n== Setup: cria usuario via login ==")
r = client.post("/v1/auth/device", json={"device_id": "dev-ssv"})
uid = r.json()["user_id"]
checa(r.status_code == 200, f"login ok, user_id={uid}")

# Conteudo no formato do AdMob (ordem dos params preservada; signature/key_id por ultimo).
base = (
    "ad_network=5450213213286189855&ad_unit=1234&reward_amount=1"
    f"&reward_item=tokens&timestamp=1700000000000&transaction_id=tx-aaa-1"
    f"&user_id={uid}&custom_data=ad_video"
)

print("\n== 1. Callback assinado valido credita 500 tokens ==")
r = assina_e_chama(base)
checa(r.status_code == 200, f"SSV valido retorna 200 (got {r.status_code}: {r.text})")
r2 = client.post("/v1/auth/device", json={"device_id": "dev-ssv"})
tok = r2.json()["access_token"]
cart = client.get("/v1/carteira", headers={"Authorization": f"Bearer {tok}"}).json()
checa(cart["tokens"] == 500, f"saldo = 500 apos SSV (got {cart['tokens']})")

print("\n== 2. Mesmo transaction_id (replay) nao credita de novo ==")
r = assina_e_chama(base)
checa(r.status_code == 200 and r.json().get("duplicado") is True, "replay -> 200 duplicado")
cart = client.get("/v1/carteira", headers={"Authorization": f"Bearer {tok}"}).json()
checa(cart["tokens"] == 500, f"saldo continua 500 (got {cart['tokens']})")

print("\n== 3. Assinatura corrompida e rejeitada (403) ==")
base2 = base.replace("tx-aaa-1", "tx-bbb-2")
r = assina_e_chama(base2, corromper=True)
checa(r.status_code == 403, f"assinatura falsa -> 403 (got {r.status_code})")
cart = client.get("/v1/carteira", headers={"Authorization": f"Bearer {tok}"}).json()
checa(cart["tokens"] == 500, "saldo nao mudou com assinatura falsa")

print("\n== 4. key_id desconhecido e rejeitado ==")
r = assina_e_chama(base.replace("tx-aaa-1", "tx-ccc-3"), key_id="inexistente")
checa(r.status_code == 403, f"key_id desconhecido -> 403 (got {r.status_code})")

print("\n" + ("=" * 48))
if falhas:
    print(f"RESULTADO: {len(falhas)} FALHA(S)")
    for f in falhas:
        print("  - " + f)
    raise SystemExit(1)
print("RESULTADO: TODOS OS TESTES SSV PASSARAM")
