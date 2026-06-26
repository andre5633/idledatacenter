from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy.orm import Session

from ..database import get_db
from ..security import get_current_user
from ..schemas import AdRewardIn, CreditoOut
from ..tasks import TAREFAS
from .. import crud, models, ssv

router = APIRouter(prefix="/v1/tarefas", tags=["tarefas"])


@router.get("")
def listar_tarefas():
    return TAREFAS


@router.post("/ad/recompensa", response_model=CreditoOut)
def recompensa_ad(
    body: AdRewardIn,
    user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Credito por anuncio (fluxo DEV/cliente).

    Em PRODUCAO, troque a confianca no cliente pelo callback SSV abaixo:
    o cliente so dispara o anuncio; quem credita e o servidor da rede de ads
    chamando /v1/ssv/admob. Mantemos este endpoint para testar a economia.
    """
    try:
        creditado = crud.creditar_ad(db, user, body.task_id, body.reward_id)
    except crud.CreditError as e:
        raise HTTPException(status_code=400, detail=str(e))
    return CreditoOut(
        creditado=creditado,
        tokens=user.tokens,
        saldo_reais=crud.saldo_reais(user.tokens),
    )


@router.get("/ssv/admob")
def ssv_admob(request: Request, db: Session = Depends(get_db)):
    """AdMob Server-Side Verification: o Google chama aqui quando o usuario
    assiste o anuncio ate o fim. So creditamos depois de validar a assinatura.

    O cliente configura no anuncio:
      user_id     = id do usuario no nosso backend
      custom_data = task_id (ex.: "ad_video")
    """
    params = request.query_params
    signature = params.get("signature")
    key_id = params.get("key_id")
    if not signature or not key_id:
        raise HTTPException(status_code=400, detail="Assinatura ausente")

    # Conteudo assinado = query string ate (sem incluir) "&signature=".
    q = request.url.query
    idx = q.find("&signature=")
    if idx == -1:
        raise HTTPException(status_code=400, detail="Query invalida")
    content = q[:idx].encode()

    if not ssv.verificar(content, signature, key_id):
        raise HTTPException(status_code=403, detail="Assinatura invalida")

    user_id = params.get("user_id")
    transaction_id = params.get("transaction_id")
    task_id = params.get("custom_data") or "ad_video"
    if not user_id or not transaction_id:
        raise HTTPException(status_code=400, detail="Parametros faltando")

    user = db.get(models.User, int(user_id))
    if user is None:
        raise HTTPException(status_code=404, detail="Usuario nao encontrado")

    # transaction_id (unico por recompensa) = reward_id -> idempotencia.
    try:
        crud.creditar_ad(db, user, task_id, transaction_id)
    except crud.CreditError as e:
        # Replay: ja creditamos. Responde 200 pro AdMob nao reenviar pra sempre.
        if "ja processada" in str(e):
            return {"ok": True, "duplicado": True}
        raise HTTPException(status_code=400, detail=str(e))
    return {"ok": True}
