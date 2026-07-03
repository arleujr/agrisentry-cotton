from __future__ import annotations

from uuid import UUID

from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.context import RequestContext
from app.config import Settings
from app.repositories.applications import create_field_application
from app.repositories.assessments import assert_crop_cycle_is_submittable
from app.repositories.idempotency import (
    complete_idempotency_key,
    reserve_idempotency_key,
)
from app.schemas.applications import (
    FieldApplicationCreate,
    FieldApplicationResponse,
)
from app.services.hashing import sha256_json

IDEMPOTENCY_SCOPE = "field-application.create"


async def record_application(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    crop_cycle_id: UUID,
    idempotency_key: str,
    payload: FieldApplicationCreate,
) -> FieldApplicationResponse:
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
        return FieldApplicationResponse.model_validate(
            replay.response_body
        )

    application_id = await create_field_application(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        crop_cycle_id=crop_cycle_id,
        payload=payload,
    )
    response = FieldApplicationResponse(
        id=application_id,
        crop_cycle_id=crop_cycle_id,
        assessment_id=payload.assessment_id,
        status=payload.status,
        application_mode=payload.application_mode,
        planned_at=payload.planned_at,
        applied_at=payload.applied_at,
        treated_area_ha=payload.treated_area_ha,
        components=[
            component.model_dump(mode="json", exclude_none=True)
            for component in payload.components
        ],
    )
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=IDEMPOTENCY_SCOPE,
        key=idempotency_key,
        resource_type="field_application",
        resource_id=application_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response
