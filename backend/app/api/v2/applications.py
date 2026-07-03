from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, status

from app.api.dependencies import RequestContextDep, TenantSessionDep
from app.config import Settings, get_settings
from app.repositories.applications import list_field_applications
from app.schemas.applications import (
    FieldApplicationCreate,
    FieldApplicationResponse,
)
from app.services.application_recording import record_application

router = APIRouter(tags=["field-applications"])


@router.post(
    "/crop-cycles/{crop_cycle_id}/applications",
    response_model=FieldApplicationResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_field_application(
    crop_cycle_id: UUID,
    payload: FieldApplicationCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> FieldApplicationResponse:
    return await record_application(
        session,
        settings=settings,
        context=context,
        crop_cycle_id=crop_cycle_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get(
    "/crop-cycles/{crop_cycle_id}/applications",
    response_model=list[FieldApplicationResponse],
)
async def read_field_applications(
    crop_cycle_id: UUID,
    session: TenantSessionDep,
    limit: Annotated[int, Query(ge=1, le=200)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[FieldApplicationResponse]:
    rows = await list_field_applications(
        session,
        crop_cycle_id=crop_cycle_id,
        limit=limit,
        offset=offset,
    )
    return [
        FieldApplicationResponse.model_validate(row)
        for row in rows
    ]
