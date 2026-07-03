from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, status

from app.api.dependencies import RequestContextDep, TenantSessionDep
from app.config import Settings, get_settings
from app.repositories.fields import get_field, list_fields, update_field
from app.schemas.fields import (
    FieldBoundaryInput,
    FieldCreate,
    FieldResponse,
    FieldUpdate,
)
from app.services.operational_management import (
    create_field_resource,
    replace_field_boundary_resource,
)

router = APIRouter(prefix="/fields", tags=["fields"])


@router.post(
    "",
    response_model=FieldResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_registered_field(
    payload: FieldCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> FieldResponse:
    return await create_field_resource(
        session,
        settings=settings,
        context=context,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get("", response_model=list[FieldResponse])
async def read_registered_fields(
    session: TenantSessionDep,
    limit: Annotated[int, Query(ge=1, le=200)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[FieldResponse]:
    return [
        FieldResponse.model_validate(row)
        for row in await list_fields(session, limit=limit, offset=offset)
    ]


@router.get("/{field_id}", response_model=FieldResponse)
async def read_registered_field(
    field_id: UUID,
    session: TenantSessionDep,
) -> FieldResponse:
    return FieldResponse.model_validate(
        await get_field(session, field_id=field_id)
    )


@router.patch("/{field_id}", response_model=FieldResponse)
async def patch_registered_field(
    field_id: UUID,
    payload: FieldUpdate,
    context: RequestContextDep,
    session: TenantSessionDep,
) -> FieldResponse:
    await update_field(
        session,
        organization_id=context.organization_id,
        field_id=field_id,
        payload=payload,
    )
    return FieldResponse.model_validate(
        await get_field(session, field_id=field_id)
    )


@router.put("/{field_id}/boundary", response_model=FieldResponse)
async def replace_registered_field_boundary(
    field_id: UUID,
    payload: FieldBoundaryInput,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> FieldResponse:
    return await replace_field_boundary_resource(
        session,
        settings=settings,
        context=context,
        field_id=field_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )
