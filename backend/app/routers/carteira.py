from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..security import get_current_user
from ..schemas import CarteiraOut, TransacaoOut
from .. import crud, models

router = APIRouter(prefix="/v1/carteira", tags=["carteira"])


@router.get("", response_model=CarteiraOut)
def get_carteira(user: models.User = Depends(get_current_user)):
    return CarteiraOut(
        tokens=user.tokens,
        total_ganho=user.total_ganho,
        total_sacado=user.total_sacado,
        saldo_reais=crud.saldo_reais(user.tokens),
        pode_sacar=crud.pode_sacar(user),
        pix_key=user.pix_key,
    )


@router.get("/historico", response_model=list[TransacaoOut])
def historico(
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return db.scalars(
        select(models.Transaction)
        .where(models.Transaction.user_id == user.id)
        .order_by(models.Transaction.id.desc())
        .limit(100)
    ).all()
