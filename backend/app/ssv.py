"""Verificacao da assinatura do AdMob Server-Side Verification (SSV).

O AdMob faz um GET no nosso callback com a recompensa e uma ASSINATURA ECDSA
(SHA-256). Provamos que a chamada veio mesmo do Google verificando a assinatura
contra as chaves publicas que o Google publica.

Doc: https://developers.google.com/admob/android/rewarded-video-ssv

Conteudo assinado = a query string ATE (sem incluir) "&signature=".
Os dois ultimos parametros sao sempre `signature` e `key_id`, nessa ordem.
"""
import base64

import httpx
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.serialization import load_pem_public_key
from cryptography.exceptions import InvalidSignature

VERIFIER_KEYS_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json"

_keys: dict = {}   # key_id (str) -> objeto de chave publica


def _b64url_decode(s: str) -> bytes:
    pad = "=" * (-len(s) % 4)
    return base64.urlsafe_b64decode(s + pad)


def carregar_chaves(force: bool = False) -> None:
    """Baixa e cacheia as chaves publicas do Google."""
    global _keys
    if _keys and not force:
        return
    resp = httpx.get(VERIFIER_KEYS_URL, timeout=10.0)
    resp.raise_for_status()
    novo = {}
    for k in resp.json().get("keys", []):
        pem = k.get("pem")
        kid = str(k.get("keyId"))
        if pem:
            novo[kid] = load_pem_public_key(pem.encode())
    _keys = novo


def registrar_chave_teste(key_id, public_key) -> None:
    """Injeta uma chave publica (usado nos testes para simular o AdMob)."""
    _keys[str(key_id)] = public_key


def verificar(content: bytes, signature_b64url: str, key_id: str) -> bool:
    kid = str(key_id)
    if kid not in _keys:
        try:
            carregar_chaves(force=True)
        except Exception:
            return False
    pk = _keys.get(kid)
    if pk is None:
        return False
    try:
        sig = _b64url_decode(signature_b64url)
        pk.verify(sig, content, ec.ECDSA(hashes.SHA256()))
        return True
    except (InvalidSignature, ValueError, Exception):
        return False
