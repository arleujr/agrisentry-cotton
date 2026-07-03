from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, status

from app.api.dependencies import RequestContextDep, TenantSessionDep
from app.config import Settings, get_settings
from app.repositories.assessments import (
    get_assessment_detail,
    get_assessment_status,
)
from app.schemas.assessments import (
    AssessmentAccepted,
    AssessmentCreate,
    AssessmentDetailResponse,
    AssessmentStatusResponse,
)
from app.services.assessment_submission import submit_assessment

router = APIRouter(tags=["application-assessments"])


@router.post(
    "/crop-cycles/{crop_cycle_id}/application-assessments",
    response_model=AssessmentAccepted,
    status_code=status.HTTP_202_ACCEPTED,
)
async def create_application_assessment(
    crop_cycle_id: UUID,
    payload: AssessmentCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> AssessmentAccepted:
    return await submit_assessment(
        session,
        settings=settings,
        context=context,
        crop_cycle_id=crop_cycle_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get(
    "/application-assessments/{assessment_id}/status",
    response_model=AssessmentStatusResponse,
)
async def read_application_assessment_status(
    assessment_id: UUID,
    session: TenantSessionDep,
) -> AssessmentStatusResponse:
    data = await get_assessment_status(
        session,
        assessment_id=assessment_id,
    )
    return AssessmentStatusResponse.model_validate(data)


@router.get(
    "/application-assessments/{assessment_id}",
    response_model=AssessmentDetailResponse,
)
async def read_application_assessment(
    assessment_id: UUID,
    session: TenantSessionDep,
) -> AssessmentDetailResponse:
    data = await get_assessment_detail(
        session,
        assessment_id=assessment_id,
    )
    return AssessmentDetailResponse.model_validate(data)
