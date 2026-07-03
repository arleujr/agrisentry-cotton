from __future__ import annotations

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel


class GuestLoginResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_at: datetime
    organization_id: UUID
    user_id: UUID
