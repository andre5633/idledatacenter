from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..database import get_db
from ..schemas import DeviceLogin, TokenOut
from ..security import create_access_token
from .. import crud

router = APIRouter(prefix="/v1/auth", tags=["auth"])


@router.post("/device", response_model=TokenOut)
def login_device(body: DeviceLogin, db: Session = Depends(get_db)):
    """Login/cadastro por device_id. Cliente gera um UUID estavel por aparelho."""
    user = crud.get_or_create_user(db, body.device_id)
    return TokenOut(access_token=create_access_token(user.id), user_id=user.id)
