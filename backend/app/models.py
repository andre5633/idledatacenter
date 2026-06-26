from datetime import datetime, timezone

from sqlalchemy import String, Integer, DateTime, Float, ForeignKey
from sqlalchemy.orm import Mapped, mapped_column

from .database import Base


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    device_id: Mapped[str] = mapped_column(String, unique=True, index=True)
    pix_key: Mapped[str] = mapped_column(String, default="")
    tokens: Mapped[int] = mapped_column(Integer, default=0)
    total_ganho: Mapped[int] = mapped_column(Integer, default=0)
    total_sacado: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class Transaction(Base):
    """Livro-razao (ledger): fonte da verdade de todo movimento de tokens."""

    __tablename__ = "transactions"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    tipo: Mapped[str] = mapped_column(String)       # credito / saque
    origem: Mapped[str] = mapped_column(String)
    tokens: Mapped[int] = mapped_column(Integer)    # delta (+credito / -saque)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class AdReward(Base):
    """Cada anuncio assistido. reward_id unico => idempotencia (anti-replay)."""

    __tablename__ = "ad_rewards"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    task_id: Mapped[str] = mapped_column(String)
    reward_id: Mapped[str] = mapped_column(String, unique=True, index=True)
    tokens: Mapped[int] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)


class Withdrawal(Base):
    __tablename__ = "withdrawals"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    valor_reais: Mapped[float] = mapped_column(Float)
    tokens: Mapped[int] = mapped_column(Integer)
    pix_key: Mapped[str] = mapped_column(String)
    status: Mapped[str] = mapped_column(String, default="pendente")  # pendente/processando/pago/recusado
    created_at: Mapped[datetime] = mapped_column(DateTime, default=utcnow)
