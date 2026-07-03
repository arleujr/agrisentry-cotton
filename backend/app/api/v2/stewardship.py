from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, Header, status

from app.api.dependencies import RequestContextDep, TenantSessionDep
from app.config import Settings, get_settings
from app.repositories.stewardship import list_required_programs
from app.schemas.stewardship import (
    RefugeAreaCreate,
    StewardshipPlanCreate,
    StewardshipStatusResponse,
)
from app.services.stewardship_management import (
    ResourceCreated,
    create_plan_resource,
    create_refuge_resource,
    get_status_resources,
    refresh_metrics_resource,
)

router = APIRouter(tags=["stewardship"])


@router.get(
    "/catalog/technology-stacks/{technology_stack_id}/stewardship-programs"
)
async def read_required_stewardship_programs(
    technology_stack_id: UUID,
    session: TenantSessionDep,
) -> list[dict[str, Any]]:
    return await list_required_programs(
        session,
        technology_stack_id=technology_stack_id,
    )


@router.post(
    "/crop-cycles/{crop_cycle_id}/stewardship-plans",
    response_model=ResourceCreated,
    status_code=status.HTTP_201_CREATED,
)
async def create_crop_cycle_stewardship_plan(
    crop_cycle_id: UUID,
    payload: StewardshipPlanCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> ResourceCreated:
    return await create_plan_resource(
        session,
        settings=settings,
        context=context,
        crop_cycle_id=crop_cycle_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get(
    "/crop-cycles/{crop_cycle_id}/stewardship-plans",
    response_model=list[StewardshipStatusResponse],
)
async def read_crop_cycle_stewardship_status(
    crop_cycle_id: UUID,
    session: TenantSessionDep,
) -> list[StewardshipStatusResponse]:
    return await get_status_resources(
        session,
        crop_cycle_id=crop_cycle_id,
    )


@router.post(
    "/stewardship-plans/{stewardship_plan_id}/refuge-areas",
    response_model=ResourceCreated,
    status_code=status.HTTP_201_CREATED,
)
async def create_stewardship_refuge_area(
    stewardship_plan_id: UUID,
    payload: RefugeAreaCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> ResourceCreated:
    return await create_refuge_resource(
        session,
        settings=settings,
        context=context,
        stewardship_plan_id=stewardship_plan_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.post(
    "/stewardship-plans/{stewardship_plan_id}/refresh-metrics",
    response_model=ResourceCreated,
)
async def refresh_stewardship_spatial_metrics(
    stewardship_plan_id: UUID,
    context: RequestContextDep,
    session: TenantSessionDep,
) -> ResourceCreated:
    return await refresh_metrics_resource(
        session,
        organization_id=context.organization_id,
        stewardship_plan_id=stewardship_plan_id,
    )
