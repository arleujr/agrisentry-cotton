from __future__ import annotations

from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.pool import NullPool

from app.auth.context import RequestContext
from app.config import get_settings

_engine: AsyncEngine | None = None
_session_factory: async_sessionmaker[AsyncSession] | None = None


def get_engine() -> AsyncEngine:
    global _engine
    if _engine is None:
        settings = get_settings()
        engine_options: dict[str, object] = {
            "pool_pre_ping": True,
        }
        if settings.database_null_pool:
            engine_options["poolclass"] = NullPool
        else:
            engine_options["pool_size"] = settings.database_pool_size
            engine_options["max_overflow"] = settings.database_max_overflow

        _engine = create_async_engine(
            settings.database_url,
            **engine_options,
        )
    return _engine


def get_session_factory() -> async_sessionmaker[AsyncSession]:
    global _session_factory
    if _session_factory is None:
        _session_factory = async_sessionmaker(
            get_engine(),
            expire_on_commit=False,
            autoflush=False,
        )
    return _session_factory


async def dispose_engine() -> None:
    global _engine, _session_factory
    if _engine is not None:
        await _engine.dispose()
    _engine = None
    _session_factory = None


async def set_local_role(
    session: AsyncSession,
    role_name: str,
) -> None:
    allowed_roles = {
        "agrisentry_runtime",
        "agrisentry_worker",
        "agrisentry_catalog_editor",
        "agrisentry_admin",
    }
    if role_name not in allowed_roles:
        raise ValueError(f"Unsupported database role: {role_name}")
    await session.execute(text(f"SET LOCAL ROLE {role_name}"))


async def set_request_context(
    session: AsyncSession,
    context: RequestContext,
) -> None:
    await session.execute(
        text(
            """
            SELECT shared.set_request_context(
                :organization_id,
                :user_id,
                :request_id,
                :correlation_id,
                CAST(:actor_type AS shared.actor_type)
            )
            """
        ),
        {
            "organization_id": context.organization_id,
            "user_id": context.user_id,
            "request_id": context.request_id,
            "correlation_id": context.correlation_id,
            "actor_type": context.actor_type,
        },
    )


@asynccontextmanager
async def tenant_transaction(
    context: RequestContext,
) -> AsyncIterator[AsyncSession]:
    factory = get_session_factory()
    async with factory() as session, session.begin():
        await set_local_role(
            session,
            get_settings().database_runtime_role,
        )
        await set_request_context(session, context)
        yield session


@asynccontextmanager
async def worker_transaction(
    *,
    organization_id: UUID,
    user_id: UUID,
    request_id: str,
    correlation_id: str,
) -> AsyncIterator[AsyncSession]:
    context = RequestContext(
        organization_id=organization_id,
        user_id=user_id,
        request_id=request_id,
        correlation_id=correlation_id,
        actor_type="SERVICE",
        roles=("WORKER",),
        is_guest=False,
    )
    factory = get_session_factory()
    async with factory() as session, session.begin():
        await set_local_role(
            session,
            get_settings().database_worker_role,
        )
        await set_request_context(session, context)
        yield session


@asynccontextmanager
async def dispatcher_transaction() -> AsyncIterator[AsyncSession]:
    factory = get_session_factory()
    async with factory() as session, session.begin():
        await set_local_role(
            session,
            get_settings().database_worker_role,
        )
        yield session
