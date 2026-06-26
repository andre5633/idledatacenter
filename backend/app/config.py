from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Configuracao lida de variaveis de ambiente / arquivo .env."""

    secret_key: str = "dev-insecure-change-me"
    access_token_expire_minutes: int = 60 * 24 * 30   # 30 dias
    database_url: str = "sqlite:///./carteira.db"

    # ── Economia (espelha o cliente Godot: 100 tokens = R$ 0,01) ──────────
    tokens_por_real: int = 10000
    saque_minimo_tokens: int = 100000        # R$ 10,00

    # ── Antifraude ────────────────────────────────────────────────────────
    primeiro_saque_delay_horas: int = 24

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
