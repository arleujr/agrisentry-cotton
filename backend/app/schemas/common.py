from __future__ import annotations

from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

LocaleCode = Literal["pt-BR", "en"]


class I18nText(BaseModel):
    model_config = ConfigDict(extra="forbid")

    pt_BR: str | None = Field(default=None, alias="pt-BR")
    en: str | None = None

    def as_dict(self) -> dict[str, str]:
        result: dict[str, str] = {}
        if self.pt_BR:
            result["pt-BR"] = self.pt_BR
        if self.en:
            result["en"] = self.en
        return result


class ApiError(BaseModel):
    code: str
    message: str
    details: dict[str, Any] = Field(default_factory=dict)


class HealthResponse(BaseModel):
    status: Literal["ok", "degraded"]
    service: str
    timestamp: datetime


class Pagination(BaseModel):
    limit: int = Field(default=50, ge=1, le=200)
    offset: int = Field(default=0, ge=0)


class ResourceReference(BaseModel):
    id: UUID
    type: str
