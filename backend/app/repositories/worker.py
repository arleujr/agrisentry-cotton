from __future__ import annotations

import json
from typing import Any
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession


async def claim_job(
    session: AsyncSession,
    *,
    organization_id: UUID,
    job_id: UUID,
    worker_name: str,
) -> int | None:
    result = await session.execute(
        text(
            """
            SELECT decision.claim_job(
                :organization_id,
                :job_id,
                :worker_name
            )
            """
        ),
        {
            "organization_id": organization_id,
            "job_id": job_id,
            "worker_name": worker_name,
        },
    )
    value = result.scalar_one_or_none()
    return int(value) if value is not None else None


async def complete_job(
    session: AsyncSession,
    *,
    organization_id: UUID,
    job_id: UUID,
    worker_name: str,
    result_reference: dict[str, Any],
) -> None:
    await session.execute(
        text(
            """
            SELECT decision.complete_job(
                :organization_id,
                :job_id,
                :worker_name,
                CAST(:result_reference AS JSONB)
            )
            """
        ),
        {
            "organization_id": organization_id,
            "job_id": job_id,
            "worker_name": worker_name,
            "result_reference": json.dumps(result_reference, default=str),
        },
    )


async def fail_job(
    session: AsyncSession,
    *,
    organization_id: UUID,
    job_id: UUID,
    worker_name: str,
    error_code: str,
    error_message: str,
    retry_seconds: int,
) -> str:
    result = await session.execute(
        text(
            """
            SELECT decision.fail_job(
                :organization_id,
                :job_id,
                :worker_name,
                :error_code,
                :error_message,
                :retry_seconds
            )
            """
        ),
        {
            "organization_id": organization_id,
            "job_id": job_id,
            "worker_name": worker_name,
            "error_code": error_code,
            "error_message": error_message,
            "retry_seconds": retry_seconds,
        },
    )
    return str(result.scalar_one())


async def recover_stale_work(
    session: AsyncSession,
    *,
    outbox_stale_seconds: int = 120,
    job_stale_seconds: int = 300,
) -> dict[str, int]:
    result = await session.execute(
        text(
            """
            SELECT
                integration.requeue_stale_outbox_claims(
                    :outbox_stale_seconds
                ) AS recovered_outbox,
                decision.requeue_stale_jobs(
                    :job_stale_seconds
                ) AS recovered_jobs
            """
        ),
        {
            "outbox_stale_seconds": outbox_stale_seconds,
            "job_stale_seconds": job_stale_seconds,
        },
    )
    row = result.mappings().one()
    return {
        "recovered_outbox": int(row["recovered_outbox"]),
        "recovered_jobs": int(row["recovered_jobs"]),
    }


async def claim_outbox_events(
    session: AsyncSession,
    *,
    worker_name: str,
    batch_size: int,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT *
                FROM integration.claim_outbox_events(
                    :worker_name,
                    :batch_size
                )
                """
            ),
            {
                "worker_name": worker_name,
                "batch_size": batch_size,
            },
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def mark_outbox_published(
    session: AsyncSession,
    *,
    event_id: UUID,
    worker_name: str,
) -> None:
    await session.execute(
        text(
            """
            SELECT integration.mark_outbox_published(
                :event_id,
                :worker_name
            )
            """
        ),
        {
            "event_id": event_id,
            "worker_name": worker_name,
        },
    )


async def mark_outbox_failed(
    session: AsyncSession,
    *,
    event_id: UUID,
    worker_name: str,
    error: str,
    retry_seconds: int,
) -> str:
    result = await session.execute(
        text(
            """
            SELECT integration.mark_outbox_failed(
                :event_id,
                :worker_name,
                :error,
                :retry_seconds
            )
            """
        ),
        {
            "event_id": event_id,
            "worker_name": worker_name,
            "error": error,
            "retry_seconds": retry_seconds,
        },
    )
    return str(result.scalar_one())
