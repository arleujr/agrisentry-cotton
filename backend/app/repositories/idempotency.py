from __future__ import annotations

import json
from dataclasses import dataclass
from typing import Any
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import IdempotencyConflictError, IdempotencyInProgressError


@dataclass(frozen=True, slots=True)
class IdempotencyReplay:
    status_code: int
    response_body: dict[str, Any]


async def reserve_idempotency_key(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    scope: str,
    key: str,
    request_hash: str,
    ttl_hours: int,
) -> IdempotencyReplay | None:
    await session.execute(
        text(
            """
            DELETE FROM decision.idempotency_keys
            WHERE organization_id = :organization_id
              AND scope = :scope
              AND idempotency_key = :key
              AND expires_at <= CURRENT_TIMESTAMP
            """
        ),
        {
            "organization_id": organization_id,
            "scope": scope,
            "key": key,
        },
    )

    inserted = await session.execute(
        text(
            """
            INSERT INTO decision.idempotency_keys (
                organization_id,
                scope,
                idempotency_key,
                request_hash_sha256,
                expires_at,
                created_by
            )
            VALUES (
                :organization_id,
                :scope,
                :key,
                :request_hash,
                CURRENT_TIMESTAMP + make_interval(hours => :ttl_hours),
                :user_id
            )
            ON CONFLICT (
                organization_id,
                scope,
                idempotency_key
            )
            DO NOTHING
            RETURNING idempotency_key
            """
        ),
        {
            "organization_id": organization_id,
            "scope": scope,
            "key": key,
            "request_hash": request_hash,
            "ttl_hours": ttl_hours,
            "user_id": user_id,
        },
    )
    if inserted.scalar_one_or_none() is not None:
        return None

    existing = (
        await session.execute(
            text(
                """
                SELECT
                    request_hash_sha256,
                    response_status,
                    response_body
                FROM decision.idempotency_keys
                WHERE organization_id = :organization_id
                  AND scope = :scope
                  AND idempotency_key = :key
                  AND expires_at > CURRENT_TIMESTAMP
                FOR UPDATE
                """
            ),
            {
                "organization_id": organization_id,
                "scope": scope,
                "key": key,
            },
        )
    ).mappings().one_or_none()

    if existing is None:
        raise IdempotencyInProgressError(
            "Idempotency key could not be reserved; retry the request"
        )

    if existing["request_hash_sha256"] != request_hash:
        raise IdempotencyConflictError(
            "The same Idempotency-Key was used with a different request body"
        )

    if existing["response_status"] is None or existing["response_body"] is None:
        raise IdempotencyInProgressError(
            "An equivalent request is already being processed"
        )

    body = existing["response_body"]
    if isinstance(body, str):
        body = json.loads(body)

    return IdempotencyReplay(
        status_code=int(existing["response_status"]),
        response_body=dict(body),
    )


async def complete_idempotency_key(
    session: AsyncSession,
    *,
    organization_id: UUID,
    scope: str,
    key: str,
    resource_type: str,
    resource_id: UUID,
    response_status: int,
    response_body: dict[str, Any],
) -> None:
    await session.execute(
        text(
            """
            UPDATE decision.idempotency_keys
            SET
                resource_type = :resource_type,
                resource_id = :resource_id,
                response_status = :response_status,
                response_body = CAST(:response_body AS JSONB),
                updated_at = CURRENT_TIMESTAMP
            WHERE organization_id = :organization_id
              AND scope = :scope
              AND idempotency_key = :key
            """
        ),
        {
            "organization_id": organization_id,
            "scope": scope,
            "key": key,
            "resource_type": resource_type,
            "resource_id": resource_id,
            "response_status": response_status,
            "response_body": json.dumps(response_body, default=str),
        },
    )
