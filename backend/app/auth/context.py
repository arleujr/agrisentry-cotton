from __future__ import annotations

from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

ActorType = Literal["USER", "SERVICE", "SYSTEM", "GUEST"]


class RequestContext(BaseModel):
    model_config = ConfigDict(frozen=True)

    organization_id: UUID
    user_id: UUID
    request_id: str = Field(min_length=1, max_length=200)
    correlation_id: str = Field(min_length=1, max_length=200)
    actor_type: ActorType
    roles: tuple[str, ...] = ()
    is_guest: bool = False

    def has_role(self, role: str) -> bool:
        normalized = role.upper()
        return any(item.upper() == normalized for item in self.roles)
