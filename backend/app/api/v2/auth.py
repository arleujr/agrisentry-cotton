from __future__ import annotations

from datetime import UTC, datetime, timedelta
from typing import Annotated

from fastapi import APIRouter, Depends

from app.auth.tokens import create_access_token
from app.config import Settings, get_settings
from app.schemas.auth import GuestLoginResponse

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/guest", response_model=GuestLoginResponse)
async def guest_login(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GuestLoginResponse:
    token = create_access_token(
        settings=settings,
        user_id=settings.demo_user_id,
        organization_id=settings.demo_organization_id,
        roles=("GUEST", "VIEWER"),
        email=settings.demo_user_email,
        guest=True,
    )
    expires_at = datetime.now(UTC) + timedelta(
        minutes=settings.access_token_ttl_minutes
    )
    return GuestLoginResponse(
        access_token=token,
        expires_at=expires_at,
        organization_id=settings.demo_organization_id,
        user_id=settings.demo_user_id,
    )
