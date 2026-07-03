from __future__ import annotations

import asyncio
import socket
from typing import Any
from uuid import UUID

from app.config import get_settings
from app.db import dispatcher_transaction
from app.logging import logger
from app.repositories.worker import (
    claim_outbox_events,
    mark_outbox_failed,
    mark_outbox_published,
    recover_stale_work,
)
from app.tasks.celery_app import celery_app


def _worker_name() -> str:
    return f"dispatcher:{socket.gethostname()}"


async def _dispatch_outbox() -> dict[str, int]:
    settings = get_settings()
    worker_name = _worker_name()
    published = 0
    failed = 0

    async with dispatcher_transaction() as session:
        events = await claim_outbox_events(
            session,
            worker_name=worker_name,
            batch_size=settings.outbox_batch_size,
        )

        for event in events:
            event_id = UUID(str(event["id"]))
            try:
                if event["event_type"] != "assessment.requested":
                    raise ValueError(
                        f"Unsupported outbox event type: {event['event_type']}"
                    )

                payload: dict[str, Any] = dict(event["payload"])
                job_id = str(payload["job_id"])
                celery_app.send_task(
                    "agrisentry.evaluate_assessment",
                    kwargs={
                        "organization_id": str(payload["organization_id"]),
                        "assessment_id": str(payload["assessment_id"]),
                        "job_id": job_id,
                        "correlation_id": (
                            event.get("correlation_id")
                            or f"job:{job_id}"
                        ),
                    },
                    task_id=job_id,
                    queue="assessments",
                )
                await mark_outbox_published(
                    session,
                    event_id=event_id,
                    worker_name=worker_name,
                )
                published += 1
            except Exception as exc:
                await mark_outbox_failed(
                    session,
                    event_id=event_id,
                    worker_name=worker_name,
                    error=str(exc),
                    retry_seconds=settings.outbox_retry_seconds,
                )
                failed += 1
                logger.exception(
                    "outbox_dispatch_failed",
                    event_id=str(event_id),
                    error=str(exc),
                )

    return {
        "published": published,
        "failed": failed,
    }


@celery_app.task(
    name="agrisentry.dispatch_outbox",
    ignore_result=True,
)
def dispatch_outbox() -> dict[str, int]:
    return asyncio.run(_dispatch_outbox())


async def _recover_stale_work() -> dict[str, int]:
    async with dispatcher_transaction() as session:
        return await recover_stale_work(session)


@celery_app.task(
    name="agrisentry.recover_stale_work",
    ignore_result=True,
)
def recover_stale_work_task() -> dict[str, int]:
    return asyncio.run(_recover_stale_work())
