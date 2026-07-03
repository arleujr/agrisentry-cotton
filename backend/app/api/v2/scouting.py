from __future__ import annotations

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, status

from app.api.dependencies import RequestContextDep, TenantSessionDep
from app.config import Settings, get_settings
from app.repositories.scouting import (
    list_scouting_observations,
    list_scouting_sessions,
)
from app.schemas.scouting import (
    ScoutingObservationCreate,
    ScoutingObservationResponse,
    ScoutingSessionCreate,
    ScoutingSessionResponse,
)
from app.services.scouting_management import (
    create_observation_resource,
    create_session_resource,
)

router = APIRouter(tags=["scouting"])


@router.post(
    "/crop-cycles/{crop_cycle_id}/scouting-sessions",
    response_model=ScoutingSessionResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_crop_cycle_scouting_session(
    crop_cycle_id: UUID,
    payload: ScoutingSessionCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> ScoutingSessionResponse:
    return await create_session_resource(
        session,
        settings=settings,
        context=context,
        crop_cycle_id=crop_cycle_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get(
    "/crop-cycles/{crop_cycle_id}/scouting-sessions",
    response_model=list[ScoutingSessionResponse],
)
async def read_crop_cycle_scouting_sessions(
    crop_cycle_id: UUID,
    session: TenantSessionDep,
    limit: Annotated[int, Query(ge=1, le=200)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[ScoutingSessionResponse]:
    return [
        ScoutingSessionResponse.model_validate(row)
        for row in await list_scouting_sessions(
            session,
            crop_cycle_id=crop_cycle_id,
            limit=limit,
            offset=offset,
        )
    ]


@router.post(
    "/scouting-sessions/{scouting_session_id}/observations",
    response_model=ScoutingObservationResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_scouting_session_observation(
    scouting_session_id: UUID,
    payload: ScoutingObservationCreate,
    context: RequestContextDep,
    session: TenantSessionDep,
    settings: Annotated[Settings, Depends(get_settings)],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=8, max_length=200),
    ],
) -> ScoutingObservationResponse:
    return await create_observation_resource(
        session,
        settings=settings,
        context=context,
        scouting_session_id=scouting_session_id,
        idempotency_key=idempotency_key,
        payload=payload,
    )


@router.get(
    "/scouting-sessions/{scouting_session_id}/observations",
    response_model=list[ScoutingObservationResponse],
)
async def read_scouting_session_observations(
    scouting_session_id: UUID,
    session: TenantSessionDep,
) -> list[ScoutingObservationResponse]:
    return [
        ScoutingObservationResponse.model_validate(row)
        for row in await list_scouting_observations(
            session,
            scouting_session_id=scouting_session_id,
        )
    ]
