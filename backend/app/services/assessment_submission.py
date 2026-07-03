from __future__ import annotations

from uuid import UUID

from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.context import RequestContext
from app.config import Settings
from app.repositories.assessments import (
    assert_crop_cycle_is_submittable,
    create_assessment,
    enqueue_assessment,
)
from app.repositories.idempotency import (
    complete_idempotency_key,
    reserve_idempotency_key,
)
from app.schemas.assessments import AssessmentAccepted, AssessmentCreate
from app.services.hashing import sha256_json

IDEMPOTENCY_SCOPE = "application-assessment.create"


async def submit_assessment(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    crop_cycle_id: UUID,
    idempotency_key: str,
    payload: AssessmentCreate,
) -> AssessmentAccepted:
    await assert_crop_cycle_is_submittable(
        session,
        crop_cycle_id=crop_cycle_id,
    )

    request_hash = sha256_json(
        {
            "scope": IDEMPOTENCY_SCOPE,
            "crop_cycle_id": str(crop_cycle_id),
            "payload": payload,
        }
    )

    replay = await reserve_idempotency_key(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        scope=IDEMPOTENCY_SCOPE,
        key=idempotency_key,
        request_hash=request_hash,
        ttl_hours=settings.idempotency_ttl_hours,
    )
    if replay is not None:
        replay_body = dict(replay.response_body)
        replay_body["replayed"] = True
        return AssessmentAccepted.model_validate(replay_body)

    assessment_id, _ = await create_assessment(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        crop_cycle_id=crop_cycle_id,
        payload=payload,
    )
    job_id = await enqueue_assessment(
        session,
        organization_id=context.organization_id,
        assessment_id=assessment_id,
        user_id=context.user_id,
        correlation_id=context.correlation_id,
    )
    response = AssessmentAccepted(
        assessment_id=assessment_id,
        job_id=job_id,
        status="QUEUED",
        status_url=f"{settings.api_prefix}/application-assessments/{assessment_id}/status",
        replayed=False,
    )

    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=IDEMPOTENCY_SCOPE,
        key=idempotency_key,
        resource_type="application_assessment",
        resource_id=assessment_id,
        response_status=202,
        response_body=response.model_dump(mode="json"),
    )
    return response
