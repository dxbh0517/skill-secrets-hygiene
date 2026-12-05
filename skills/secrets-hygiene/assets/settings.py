"""app/settings.py: typed env validation with pydantic-settings.

Import once at startup and once in a build/check step (`python -c "import app.settings"`)
so missing variables fail before traffic. Errors list field names, never values.
"""
from pydantic import Field, PostgresDsn, SecretStr, ValidationError
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=(".env", ".env.local"), extra="ignore")

    database_url: PostgresDsn
    auth_secret: SecretStr = Field(min_length=32)
    redis_url: str | None = None      # optional integration with a fallback
    smtp_url: str | None = None


try:
    settings = Settings()
except ValidationError as e:  # print names and messages only
    lines = [f"  {'.'.join(map(str, err['loc']))}: {err['msg']}" for err in e.errors()]
    raise SystemExit("Invalid environment variables:\n" + "\n".join(lines)) from None
