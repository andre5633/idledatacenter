from fastapi import FastAPI

from .database import Base, engine
from .routers import auth, carteira, tarefas, saques

# MVP: cria as tabelas no boot. Em producao, use migrations (Alembic).
Base.metadata.create_all(bind=engine)

app = FastAPI(title="Carteira API", version="0.1.0")

app.include_router(auth.router)
app.include_router(carteira.router)
app.include_router(tarefas.router)
app.include_router(saques.router)


@app.get("/")
def root():
    return {"ok": True, "service": "carteira", "version": "0.1.0"}
