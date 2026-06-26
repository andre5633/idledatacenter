from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..security import get_current_user
from ..schemas import SaqueIn, SaqueOut
from .. import crud, models

router = APIRouter(prefix="/v1/saques", tags=["saques"])


@router.post("", response_model=SaqueOut)
def criar_saque(
    body: SaqueIn,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    try:
        saque = crud.criar_saque(db, user, body.pix_key)
    except crud.SaqueError as e:
        raise HTTPException(status_code=400, detail=str(e))
    # TODO: enfileirar para worker PIX (Celcoin) atualizar status pendente->pago.
    return saque


@router.get("", response_model=list[SaqueOut])
def listar_saques(
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return db.scalars(
        select(models.Withdrawal)
        .where(models.Withdrawal.user_id == user.id)
        .order_by(models.Withdrawal.id.desc())
    ).all()
