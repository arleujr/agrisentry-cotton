from __future__ import annotations

from typing import Any
from uuid import UUID

from pydantic import BaseModel
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.context import RequestContext
from app.config import Settings
from app.repositories.crop_cycles import create_crop_cycle, get_crop_cycle
from app.repositories.fields import create_field, get_field, replace_field_boundary
from app.repositories.idempotency import (
    complete_idempotency_key,
    reserve_idempotency_key,
)
from app.schemas.crop_cycles import CropCycleCreate, CropCycleResponse
from app.schemas.fields import FieldBoundaryInput, FieldCreate, FieldResponse
from app.services.hashing import sha256_json


async def _reserve[ResponseModel: BaseModel](
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    scope: str,
    idempotency_key: str,
    hash_input: Any,
    response_model: type[ResponseModel],
) -> ResponseModel | None:
    request_hash = sha256_json(hash_input)
    replay = await reserve_idempotency_key(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        scope=scope,
        key=idempotency_key,
        request_hash=request_hash,
        ttl_hours=settings.idempotency_ttl_hours,
    )
    if replay is None:
        return None
    return response_model.model_validate(replay.response_body)


async def create_field_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    idempotency_key: str,
    payload: FieldCreate,
) -> FieldResponse:
    scope = "field.create"
    replay = await _reserve(
        session,
        settings=settings,
        context=context,
        scope=scope,
        idempotency_key=idempotency_key,
        hash_input={"scope": scope, "payload": payload},
        response_model=FieldResponse,
    )
    if replay is not None:
        return replay

    field_id = await create_field(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        payload=payload,
    )
    response = FieldResponse.model_validate(
        await get_field(session, field_id=field_id)
    )
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="field",
        resource_id=field_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response


async def replace_field_boundary_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    field_id: UUID,
    idempotency_key: str,
    payload: FieldBoundaryInput,
) -> FieldResponse:
    scope = "field.boundary.replace"
    replay = await _reserve(
        session,
        settings=settings,
        context=context,
        scope=scope,
        idempotency_key=idempotency_key,
        hash_input={
            "scope": scope,
            "field_id": str(field_id),
            "payload": payload,
        },
        response_model=FieldResponse,
    )
    if replay is not None:
        return replay

    boundary_id = await replace_field_boundary(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        field_id=field_id,
        boundary=payload,
    )
    response = FieldResponse.model_validate(
        await get_field(session, field_id=field_id)
    )
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="field_boundary",
        resource_id=boundary_id,
        response_status=200,
        response_body=response.model_dump(mode="json"),
    )
    return response


async def create_crop_cycle_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    idempotency_key: str,
    payload: CropCycleCreate,
) -> CropCycleResponse:
    scope = "crop-cycle.create"
    replay = await _reserve(
        session,
        settings=settings,
        context=context,
        scope=scope,
        idempotency_key=idempotency_key,
        hash_input={"scope": scope, "payload": payload},
        response_model=CropCycleResponse,
    )
    if replay is not None:
        return replay

    cycle_id = await create_crop_cycle(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        payload=payload,
    )
    response = CropCycleResponse.model_validate(
        await get_crop_cycle(session, cycle_id=cycle_id)
    )
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="crop_cycle",
        resource_id=cycle_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response
