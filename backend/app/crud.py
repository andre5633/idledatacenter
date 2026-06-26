from datetime import datetime, timezone, timedelta

from sqlalchemy import select, func
from sqlalchemy.orm import Session

from . import models
from .config import settings
from .tasks import TAREFAS


class CreditError(Exception):
    pass


class SaqueError(Exception):
    pass


def saldo_reais(tokens: int) -> float:
    return tokens / settings.tokens_por_real


def pode_sacar(user: models.User) -> bool:
    return user.tokens >= settings.saque_minimo_tokens and user.pix_key != ""


def get_or_create_user(db: Session, device_id: str) -> models.User:
    user = db.scalar(select(models.User).where(models.User.device_id == device_id))
    if user is None:
        user = models.User(device_id=device_id)
        db.add(user)
        db.commit()
        db.refresh(user)
    return user


def _usos_hoje(db: Session, user_id: int, task_id: str) -> int:
    inicio = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)
    total = db.scalar(
        select(func.count())
        .select_from(models.AdReward)
        .where(
            models.AdReward.user_id == user_id,
            models.AdReward.task_id == task_id,
            models.AdReward.created_at >= inicio,
        )
    )
    return int(total or 0)


def creditar_ad(db: Session, user: models.User, task_id: str, reward_id: str) -> int:
    """Credita tokens por anuncio assistido. Idempotente + limite diario.

    IMPORTANTE: em producao a fonte de verdade e o callback SSV da rede de ads
    (server-to-server), nao a chamada do cliente. Aqui validamos o que da pra
    validar no servidor: idempotencia e limite. Ver routers/tarefas.py (ssv).
    """
    tarefa = TAREFAS.get(task_id)
    if tarefa is None or tarefa["tipo"] != "ad":
        raise CreditError("Tarefa invalida")

    ja_existe = db.scalar(
        select(models.AdReward).where(models.AdReward.reward_id == reward_id)
    )
    if ja_existe is not None:
        raise CreditError("Recompensa ja processada")

    limite = int(tarefa["limite"])
    if limite and _usos_hoje(db, user.id, task_id) >= limite:
        raise CreditError("Limite diario atingido")

    tokens = int(tarefa["tokens"])
    db.add(models.AdReward(user_id=user.id, task_id=task_id, reward_id=reward_id, tokens=tokens))
    db.add(models.Transaction(user_id=user.id, tipo="credito", origem=tarefa["nome"], tokens=tokens))
    user.tokens += tokens
    user.total_ganho += tokens
    db.commit()
    db.refresh(user)
    return tokens


def criar_saque(db: Session, user: models.User, pix_key: str) -> models.Withdrawal:
    pix_key = pix_key.strip()
    if not pix_key:
        raise SaqueError("Chave PIX obrigatoria")
    user.pix_key = pix_key

    if user.tokens < settings.saque_minimo_tokens:
        raise SaqueError("Saldo abaixo do minimo para saque")

    criado = user.created_at
    if criado.tzinfo is None:
        criado = criado.replace(tzinfo=timezone.utc)
    idade = datetime.now(timezone.utc) - criado
    ja_sacou = db.scalar(
        select(func.count()).select_from(models.Withdrawal).where(
            models.Withdrawal.user_id == user.id
        )
    ) or 0
    if ja_sacou == 0 and idade < timedelta(hours=settings.primeiro_saque_delay_horas):
        raise SaqueError(
            "Primeiro saque libera %dh apos criar a conta (antifraude)"
            % settings.primeiro_saque_delay_horas
        )

    tokens = user.tokens
    valor = saldo_reais(tokens)
    saque = models.Withdrawal(
        user_id=user.id, valor_reais=valor, tokens=tokens,
        pix_key=pix_key, status="pendente",
    )
    db.add(saque)
    db.add(models.Transaction(user_id=user.id, tipo="saque", origem="PIX", tokens=-tokens))
    user.tokens = 0
    user.total_sacado += tokens
    db.commit()
    db.refresh(saque)
    return saque
