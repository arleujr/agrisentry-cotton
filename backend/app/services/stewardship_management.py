from __future__ import annotations

from uuid import UUID

from pydantic import BaseModel
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.context import RequestContext
from app.config import Settings
from app.repositories.idempotency import (
    complete_idempotency_key,
    reserve_idempotency_key,
)
from app.repositories.stewardship import (
    create_refuge_area,
    create_stewardship_plan,
    list_stewardship_status,
    refresh_refuge_metrics,
)
from app.schemas.stewardship import (
    RefugeAreaCreate,
    StewardshipPlanCreate,
    StewardshipStatusResponse,
)
from app.services.hashing import sha256_json


class ResourceCreated(BaseModel):
    id: UUID
    resource_type: str


async def create_plan_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    crop_cycle_id: UUID,
    idempotency_key: str,
    payload: StewardshipPlanCreate,
) -> ResourceCreated:
    scope = "stewardship-plan.create"
    request_hash = sha256_json(
        {
            "scope": scope,
            "crop_cycle_id": str(crop_cycle_id),
            "payload": payload,
        }
    )
    replay = await reserve_idempotency_key(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        scope=scope,
        key=idempotency_key,
        request_hash=request_hash,
        ttl_hours=settings.idempotency_ttl_hours,
    )
    if replay is not None:
        return ResourceCreated.model_validate(replay.response_body)

    plan_id = await create_stewardship_plan(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        crop_cycle_id=crop_cycle_id,
        payload=payload,
    )
    response = ResourceCreated(id=plan_id, resource_type="stewardship_plan")
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="stewardship_plan",
        resource_id=plan_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response


async def create_refuge_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    stewardship_plan_id: UUID,
    idempotency_key: str,
    payload: RefugeAreaCreate,
) -> ResourceCreated:
    scope = "refuge-area.create"
    request_hash = sha256_json(
        {
            "scope": scope,
            "stewardship_plan_id": str(stewardship_plan_id),
            "payload": payload,
        }
    )
    replay = await reserve_idempotency_key(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        scope=scope,
        key=idempotency_key,
        request_hash=request_hash,
        ttl_hours=settings.idempotency_ttl_hours,
    )
    if replay is not None:
        return ResourceCreated.model_validate(replay.response_body)

    refuge_id = await create_refuge_area(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        stewardship_plan_id=stewardship_plan_id,
        payload=payload,
    )
    response = ResourceCreated(id=refuge_id, resource_type="refuge_area")
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="refuge_area",
        resource_id=refuge_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response


async def refresh_metrics_resource(
    session: AsyncSession,
    *,
    organization_id: UUID,
    stewardship_plan_id: UUID,
) -> ResourceCreated:
    metric_id = await refresh_refuge_metrics(
        session,
        organization_id=organization_id,
        stewardship_plan_id=stewardship_plan_id,
    )
    return ResourceCreated(id=metric_id, resource_type="refuge_spatial_metric")


async def get_status_resources(
    session: AsyncSession,
    *,
    crop_cycle_id: UUID,
) -> list[StewardshipStatusResponse]:
    return [
        StewardshipStatusResponse.model_validate(row)
        for row in await list_stewardship_status(
            session,
            crop_cycle_id=crop_cycle_id,
        )
    ]
