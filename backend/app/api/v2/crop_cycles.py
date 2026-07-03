from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, status

from app.api.dependencies import RequestContextDep, TenantSessionDep
from app.config import Settings, get_settings
from app.repositories.crop_cycles import (
    get_crop_cycle,
    list_crop_cycles,
    update_crop_cycle,
)
from app.schemas.crop_cycles import (
    CropCycleCreate,
    CropCycleResponse,
    CropCycleUpdate,
)
from app.services.operational_management import create_crop_cycle_resource

router = APIRouter(prefix="/crop-cycles", tags=["crop-cycles"])


@router.post(
    "",
    response_model=CropCycleResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_registered_crop_cycle(
    payload: CropCycleCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> CropCycleResponse:
    return await create_crop_cycle_resource(
        session,
        settings=settings,
        context=context,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get("", response_model=list[CropCycleResponse])
async def read_registered_crop_cycles(
    session: TenantSessionDep,
    field_id: UUID | None = Query(default=None),
    limit: Annotated[int, Query(ge=1, le=200)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[CropCycleResponse]:
    return [
        CropCycleResponse.model_validate(row)
        for row in await list_crop_cycles(
            session,
            field_id=field_id,
            limit=limit,
            offset=offset,
        )
    ]


@router.get("/{cycle_id}", response_model=CropCycleResponse)
async def read_registered_crop_cycle(
    cycle_id: UUID,
    session: TenantSessionDep,
) -> CropCycleResponse:
    return CropCycleResponse.model_validate(
        await get_crop_cycle(session, cycle_id=cycle_id)
    )


@router.patch("/{cycle_id}", response_model=CropCycleResponse)
async def patch_registered_crop_cycle(
    cycle_id: UUID,
    payload: CropCycleUpdate,
    context: RequestContextDep,
    session: TenantSessionDep,
) -> CropCycleResponse:
    await update_crop_cycle(
        session,
        organization_id=context.organization_id,
        cycle_id=cycle_id,
        payload=payload,
    )
    return CropCycleResponse.model_validate(
        await get_crop_cycle(session, cycle_id=cycle_id)
    )
