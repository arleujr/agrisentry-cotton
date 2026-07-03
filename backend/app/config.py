from __future__ import annotations

from functools import lru_cache
from typing import Annotated, Literal
from uuid import UUID

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    app_name: str = "AgriSentry - Cotton"
    environment: Literal["local", "test", "staging", "production"] = "local"
    log_level: str = "INFO"
    api_prefix: str = "/v2"

    database_url: str = "postgresql+asyncpg://mipd:mipd@postgres:5432/mipd"
    database_pool_size: int = Field(default=10, ge=1, le=100)
    database_max_overflow: int = Field(default=20, ge=0, le=200)
    database_runtime_role: str = "agrisentry_runtime"
    database_worker_role: str = "agrisentry_worker"
    database_null_pool: bool = False

    redis_url: str = "redis://redis:6379/0"
    celery_broker_url: str = "redis://redis:6379/1"
    celery_result_backend: str = "redis://redis:6379/2"

    auth_mode: Literal["trusted_headers", "jwt"] = "trusted_headers"
    jwt_secret: str = "local-development-secret-change-before-production-2026"
    jwt_algorithm: Literal["HS256", "HS384", "HS512"] = "HS256"
    jwt_issuer: str = "agrisentry-cotton"
    jwt_audience: str = "agrisentry-web"
    access_token_ttl_minutes: int = Field(default=60, ge=5, le=1440)

    demo_organization_id: UUID = UUID("b2222222-2222-4222-8222-222222222222")
    demo_user_id: UUID = UUID("a1111111-1111-4111-8111-111111111111")
    demo_user_email: str = "guest@agrisentry.demo"

    idempotency_ttl_hours: int = Field(default=24, ge=1, le=168)
    outbox_batch_size: int = Field(default=50, ge=1, le=500)
    outbox_retry_seconds: int = Field(default=15, ge=1, le=3600)
    celery_task_time_limit_seconds: int = Field(default=120, ge=15, le=1800)
    celery_task_soft_time_limit_seconds: int = Field(default=105, ge=10, le=1700)

    cors_origins: Annotated[list[str], NoDecode] = [
        "http://localhost:5173",
        "http://localhost:3000",
    ]

    @field_validator("cors_origins", mode="before")
    @classmethod
    def parse_cors_origins(cls, value: object) -> object:
        if isinstance(value, str):
            return [item.strip() for item in value.split(",") if item.strip()]
        return value

    @field_validator("api_prefix")
    @classmethod
    def normalize_prefix(cls, value: str) -> str:
        normalized = "/" + value.strip("/")
        return normalized if normalized != "/" else ""


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
