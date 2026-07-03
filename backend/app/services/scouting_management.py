from __future__ import annotations

from uuid import UUID

from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.context import RequestContext
from app.config import Settings
from app.repositories.idempotency import (
    complete_idempotency_key,
    reserve_idempotency_key,
)
from app.repositories.scouting import (
    create_scouting_observation,
    create_scouting_session,
    list_scouting_observations,
    list_scouting_sessions,
)
from app.schemas.scouting import (
    ScoutingObservationCreate,
    ScoutingObservationResponse,
    ScoutingSessionCreate,
    ScoutingSessionResponse,
)
from app.services.hashing import sha256_json


async def create_session_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    crop_cycle_id: UUID,
    idempotency_key: str,
    payload: ScoutingSessionCreate,
) -> ScoutingSessionResponse:
    scope = "scouting-session.create"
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
        return ScoutingSessionResponse.model_validate(replay.response_body)

    scouting_session_id = await create_scouting_session(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        crop_cycle_id=crop_cycle_id,
        payload=payload,
    )
    rows = await list_scouting_sessions(
        session,
        crop_cycle_id=crop_cycle_id,
        limit=200,
        offset=0,
    )
    row = next(item for item in rows if item["id"] == scouting_session_id)
    response = ScoutingSessionResponse.model_validate(row)
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="scouting_session",
        resource_id=scouting_session_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response


async def create_observation_resource(
    session: AsyncSession,
    *,
    settings: Settings,
    context: RequestContext,
    scouting_session_id: UUID,
    idempotency_key: str,
    payload: ScoutingObservationCreate,
) -> ScoutingObservationResponse:
    scope = "scouting-observation.create"
    request_hash = sha256_json(
        {
            "scope": scope,
            "scouting_session_id": str(scouting_session_id),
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
        return ScoutingObservationResponse.model_validate(replay.response_body)

    observation_id = await create_scouting_observation(
        session,
        organization_id=context.organization_id,
        user_id=context.user_id,
        scouting_session_id=scouting_session_id,
        payload=payload,
    )
    rows = await list_scouting_observations(
        session,
        scouting_session_id=scouting_session_id,
    )
    row = next(item for item in rows if item["id"] == observation_id)
    response = ScoutingObservationResponse.model_validate(row)
    await complete_idempotency_key(
        session,
        organization_id=context.organization_id,
        scope=scope,
        key=idempotency_key,
        resource_type="scouting_observation",
        resource_id=observation_id,
        response_status=201,
        response_body=response.model_dump(mode="json"),
    )
    return response
