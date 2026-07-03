from __future__ import annotations

from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

import jwt
from pydantic import BaseModel, ConfigDict, ValidationError

from app.config import Settings


class TokenClaims(BaseModel):
    model_config = ConfigDict(extra="ignore")

    sub: UUID
    organization_id: UUID
    roles: tuple[str, ...] = ()
    guest: bool = False
    iss: str
    aud: str | list[str]
    exp: int
    iat: int
    email: str | None = None


class TokenError(ValueError):
    pass


def create_access_token(
    *,
    settings: Settings,
    user_id: UUID,
    organization_id: UUID,
    roles: tuple[str, ...],
    email: str | None = None,
    guest: bool = False,
) -> str:
    now = datetime.now(UTC)
    expires_at = now + timedelta(minutes=settings.access_token_ttl_minutes)
    payload: dict[str, Any] = {
        "sub": str(user_id),
        "organization_id": str(organization_id),
        "roles": list(roles),
        "guest": guest,
        "iss": settings.jwt_issuer,
        "aud": settings.jwt_audience,
        "iat": int(now.timestamp()),
        "exp": int(expires_at.timestamp()),
    }
    if email:
        payload["email"] = email

    return jwt.encode(
        payload,
        settings.jwt_secret,
        algorithm=settings.jwt_algorithm,
    )


def decode_access_token(
    token: str,
    *,
    settings: Settings,
) -> TokenClaims:
    try:
        payload = jwt.decode(
            token,
            settings.jwt_secret,
            algorithms=[settings.jwt_algorithm],
            issuer=settings.jwt_issuer,
            audience=settings.jwt_audience,
            options={"require": ["sub", "organization_id", "iss", "aud", "iat", "exp"]},
        )
        return TokenClaims.model_validate(payload)
    except (jwt.PyJWTError, ValidationError) as exc:
        raise TokenError("Invalid or expired access token") from exc
