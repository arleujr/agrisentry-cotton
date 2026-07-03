from __future__ import annotations

from datetime import UTC, datetime

from fastapi import APIRouter
from sqlalchemy import text

from app.cache import get_redis
from app.db import get_session_factory
from app.schemas.common import HealthResponse

router = APIRouter(prefix="/health", tags=["health"])


@router.get("/live", response_model=HealthResponse)
async def live() -> HealthResponse:
    return HealthResponse(
        status="ok",
        service="agrisentry-cotton-api",
        timestamp=datetime.now(UTC),
    )


@router.get("/ready", response_model=HealthResponse)
async def ready() -> HealthResponse:
    status = "ok"
    try:
        factory = get_session_factory()
        async with factory() as session:
            await session.execute(text("SELECT 1"))
        await get_redis().ping()
    except Exception:
        status = "degraded"

    return HealthResponse(
        status=status,
        service="agrisentry-cotton-api",
        timestamp=datetime.now(UTC),
    )
