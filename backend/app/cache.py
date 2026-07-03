from __future__ import annotations

import json
from functools import lru_cache
from typing import Any

from redis.asyncio import Redis

from app.config import get_settings


@lru_cache(maxsize=1)
def get_redis() -> Redis:
    settings = get_settings()
    return Redis.from_url(
        settings.redis_url,
        encoding="utf-8",
        decode_responses=True,
    )


async def cache_json(
    key: str,
    value: Any,
    *,
    ttl_seconds: int,
) -> None:
    redis = get_redis()
    await redis.set(
        key,
        json.dumps(value, ensure_ascii=False, default=str),
        ex=ttl_seconds,
    )


async def get_cached_json(key: str) -> Any | None:
    redis = get_redis()
    raw = await redis.get(key)
    return None if raw is None else json.loads(raw)
