from __future__ import annotations

from collections.abc import AsyncIterator
from typing import Annotated
from uuid import UUID, uuid4

from fastapi import Depends, Header, HTTPException, Request, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.context import RequestContext
from app.auth.tokens import TokenError, decode_access_token
from app.config import Settings, get_settings
from app.db import tenant_transaction


def get_request_context(
    request: Request,
    settings: Annotated[Settings, Depends(get_settings)],
    authorization: Annotated[str | None, Header()] = None,
    x_organization_id: Annotated[UUID | None, Header()] = None,
    x_user_id: Annotated[UUID | None, Header()] = None,
    x_actor_type: Annotated[str | None, Header()] = None,
    x_roles: Annotated[str | None, Header()] = None,
    x_correlation_id: Annotated[str | None, Header()] = None,
) -> RequestContext:
    request_id = request.headers.get("X-Request-ID") or str(uuid4())
    correlation_id = x_correlation_id or request_id

    if settings.auth_mode == "jwt":
        if not authorization or not authorization.startswith("Bearer "):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Bearer token required",
            )
        try:
            claims = decode_access_token(
                authorization.removeprefix("Bearer ").strip(),
                settings=settings,
            )
        except TokenError as exc:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail=str(exc),
            ) from exc

        return RequestContext(
            organization_id=claims.organization_id,
            user_id=claims.sub,
            request_id=request_id,
            correlation_id=correlation_id,
            actor_type="GUEST" if claims.guest else "USER",
            roles=claims.roles,
            is_guest=claims.guest,
        )

    if x_organization_id is None or x_user_id is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="X-Organization-ID and X-User-ID are required in trusted_headers mode",
        )

    roles = tuple(
        item.strip()
        for item in (x_roles or "USER").split(",")
        if item.strip()
    )
    actor_type = (x_actor_type or "USER").upper()
    if actor_type not in {"USER", "SERVICE", "SYSTEM", "GUEST"}:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid X-Actor-Type",
        )

    return RequestContext(
        organization_id=x_organization_id,
        user_id=x_user_id,
        request_id=request_id,
        correlation_id=correlation_id,
        actor_type=actor_type,
        roles=roles,
        is_guest=actor_type == "GUEST",
    )


async def get_tenant_session(
    context: Annotated[RequestContext, Depends(get_request_context)],
) -> AsyncIterator[AsyncSession]:
    async with tenant_transaction(context) as session:
        yield session


RequestContextDep = Annotated[RequestContext, Depends(get_request_context)]
TenantSessionDep = Annotated[AsyncSession, Depends(get_tenant_session)]
