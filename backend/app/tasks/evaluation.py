from __future__ import annotations

import asyncio
import socket
from uuid import UUID

from celery.app.task import Task
from sqlalchemy import text

from app.config import get_settings
from app.db import dispatcher_transaction, worker_transaction
from app.decision.engine import AssessmentEngine
from app.logging import logger
from app.repositories.worker import (
    claim_job,
    complete_job,
    fail_job,
)
from app.tasks.celery_app import celery_app


class RetryableEvaluationError(Exception):
    def __init__(self, message: str, *, countdown: int) -> None:
        super().__init__(message)
        self.countdown = countdown


def _worker_name() -> str:
    return f"assessment-worker:{socket.gethostname()}"


async def _evaluate_assessment(
    *,
    organization_id: UUID,
    assessment_id: UUID,
    job_id: UUID,
    correlation_id: str,
) -> dict[str, object]:
    settings = get_settings()
    worker_name = _worker_name()

    async with dispatcher_transaction() as session:
        attempt = await claim_job(
            session,
            organization_id=organization_id,
            job_id=job_id,
            worker_name=worker_name,
        )

    if attempt is None:
        return {
            "status": "duplicate_or_unavailable",
            "job_id": str(job_id),
        }

    try:
        async with worker_transaction(
            organization_id=organization_id,
            user_id=settings.demo_user_id,
            request_id=f"worker:{job_id}:{attempt}",
            correlation_id=correlation_id,
        ) as session:
            result = await AssessmentEngine().evaluate(
                session,
                organization_id=organization_id,
                assessment_id=assessment_id,
                job_id=job_id,
            )
            await complete_job(
                session,
                organization_id=organization_id,
                job_id=job_id,
                worker_name=worker_name,
                result_reference={
                    "assessment_id": str(assessment_id),
                    "final_decision": result["final_decision"],
                },
            )
            return result
    except Exception as exc:
        logger.exception(
            "assessment_evaluation_failed",
            organization_id=str(organization_id),
            assessment_id=str(assessment_id),
            job_id=str(job_id),
            error=str(exc),
        )

        async with dispatcher_transaction() as session:
            next_status = await fail_job(
                session,
                organization_id=organization_id,
                job_id=job_id,
                worker_name=worker_name,
                error_code=type(exc).__name__[:100],
                error_message=str(exc),
                retry_seconds=30,
            )
            if next_status == "FAILED":
                await session.execute(
                    text(
                        """
                        UPDATE decision.application_assessments
                        SET
                            status = 'FAILED',
                            failure_code = :failure_code,
                            failure_message = :failure_message,
                            completed_at = CURRENT_TIMESTAMP,
                            updated_at = CURRENT_TIMESTAMP
                        WHERE organization_id = :organization_id
                          AND id = :assessment_id
                          AND status <> 'COMPLETED'
                        """
                    ),
                    {
                        "organization_id": organization_id,
                        "assessment_id": assessment_id,
                        "failure_code": type(exc).__name__[:100],
                        "failure_message": str(exc)[:4000],
                    },
                )

        if next_status == "RETRYING":
            raise RetryableEvaluationError(
                message=str(exc),
                countdown=30,
            ) from exc
        raise


@celery_app.task(
    bind=True,
    name="agrisentry.evaluate_assessment",
    max_retries=5,
    acks_late=True,
)
def evaluate_assessment(
    self: Task,
    *,
    organization_id: str,
    assessment_id: str,
    job_id: str,
    correlation_id: str,
) -> dict[str, object]:
    try:
        return asyncio.run(
            _evaluate_assessment(
                organization_id=UUID(organization_id),
                assessment_id=UUID(assessment_id),
                job_id=UUID(job_id),
                correlation_id=correlation_id,
            )
        )
    except RetryableEvaluationError as exc:
        raise self.retry(
            exc=exc,
            countdown=exc.countdown,
        ) from exc
