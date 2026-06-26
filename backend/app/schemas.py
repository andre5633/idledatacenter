from datetime import datetime

from pydantic import BaseModel, ConfigDict


class DeviceLogin(BaseModel):
    device_id: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user_id: int


class CarteiraOut(BaseModel):
    tokens: int
    total_ganho: int
    total_sacado: int
    saldo_reais: float
    pode_sacar: bool
    pix_key: str


class AdRewardIn(BaseModel):
    task_id: str
    reward_id: str       # UUID unico gerado pelo cliente por anuncio (anti-replay)


class CreditoOut(BaseModel):
    creditado: int
    tokens: int
    saldo_reais: float


class SaqueIn(BaseModel):
    pix_key: str


class SaqueOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    valor_reais: float
    tokens: int
    pix_key: str
    status: str
    created_at: datetime


class TransacaoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    tipo: str
    origem: str
    tokens: int
    created_at: datetime
