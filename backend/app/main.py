from __future__ import annotations

from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from datetime import UTC, datetime
from typing import Any

import structlog
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import ORJSONResponse

from app.api.router import api_router
from app.cache import get_redis
from app.config import get_settings
from app.db import dispose_engine
from app.errors import DomainError
from app.logging import configure_logging

configure_logging()
settings = get_settings()


@asynccontextmanager
async def lifespan(_: FastAPI) -> AsyncIterator[None]:
    yield
    await dispose_engine()
    await get_redis().aclose()


app = FastAPI(
    title=settings.app_name,
    version="2.1.0",
    default_response_class=ORJSONResponse,
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.middleware("http")
async def bind_request_context(
    request: Request,
    call_next: Any,
) -> Any:
    structlog.contextvars.clear_contextvars()
    structlog.contextvars.bind_contextvars(
        request_id=request.headers.get("X-Request-ID"),
        correlation_id=request.headers.get("X-Correlation-ID"),
        path=request.url.path,
        method=request.method,
    )
    response = await call_next(request)
    return response


@app.exception_handler(DomainError)
async def handle_domain_error(
    _: Request,
    exc: DomainError,
) -> ORJSONResponse:
    return ORJSONResponse(
        status_code=exc.status_code,
        content={
            "error": {
                "code": exc.code,
                "message": exc.message,
                "details": exc.details,
            }
        },
    )


@app.get("/")
async def root() -> dict[str, Any]:
    return {
        "name": settings.app_name,
        "version": "2.1.0",
        "docs": "/docs",
        "api_prefix": settings.api_prefix,
        "timestamp": datetime.now(UTC),
    }


app.include_router(api_router, prefix=settings.api_prefix)
