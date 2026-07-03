from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import NotFoundError
from app.schemas.scouting import ScoutingObservationCreate, ScoutingSessionCreate


async def create_scouting_session(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    crop_cycle_id: UUID,
    payload: ScoutingSessionCreate,
) -> UUID:
    cycle_exists = await session.scalar(
        text(
            """
            SELECT 1
            FROM tenant.field_crop_cycles
            WHERE organization_id = :organization_id
              AND id = :crop_cycle_id
            """
        ),
        {
            "organization_id": organization_id,
            "crop_cycle_id": crop_cycle_id,
        },
    )
    if cycle_exists is None:
        raise NotFoundError("Crop cycle not found")

    session_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO tenant.scouting_sessions (
                organization_id,
                id,
                crop_cycle_id,
                status,
                started_at,
                completed_at,
                method_summary,
                weather_snapshot,
                notes_i18n,
                created_by
            )
            VALUES (
                :organization_id,
                :session_id,
                :crop_cycle_id,
                CAST(:status AS tenant.scouting_session_status),
                :started_at,
                :completed_at,
                CAST(:method_summary AS JSONB),
                CAST(:weather_snapshot AS JSONB),
                CAST(:notes_i18n AS JSONB),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "session_id": session_id,
            "crop_cycle_id": crop_cycle_id,
            "status": payload.status,
            "started_at": payload.started_at,
            "completed_at": payload.completed_at,
            "method_summary": json.dumps(payload.method_summary, default=str),
            "weather_snapshot": (
                json.dumps(payload.weather_snapshot, default=str)
                if payload.weather_snapshot is not None
                else None
            ),
            "notes_i18n": (
                json.dumps(payload.notes_i18n, ensure_ascii=False)
                if payload.notes_i18n is not None
                else None
            ),
            "user_id": user_id,
        },
    )
    return session_id


async def create_scouting_observation(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    scouting_session_id: UUID,
    payload: ScoutingObservationCreate,
) -> UUID:
    session_exists = await session.scalar(
        text(
            """
            SELECT 1
            FROM tenant.scouting_sessions
            WHERE organization_id = :organization_id
              AND id = :session_id
            """
        ),
        {
            "organization_id": organization_id,
            "session_id": scouting_session_id,
        },
    )
    if session_exists is None:
        raise NotFoundError("Scouting session not found")

    observation_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO tenant.scouting_observations (
                organization_id,
                id,
                scouting_session_id,
                biological_target_id,
                sampling_method_id,
                observation_state,
                observed_at,
                point_geometry,
                evidence_metadata,
                notes_i18n,
                created_by
            )
            VALUES (
                :organization_id,
                :observation_id,
                :session_id,
                :biological_target_id,
                :sampling_method_id,
                CAST(:observation_state AS tenant.observation_state),
                :observed_at,
                CASE
                    WHEN :longitude IS NULL OR :latitude IS NULL THEN NULL
                    ELSE ST_SetSRID(
                        ST_MakePoint(:longitude, :latitude),
                        4326
                    )
                END,
                CAST(:evidence_metadata AS JSONB),
                CAST(:notes_i18n AS JSONB),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "observation_id": observation_id,
            "session_id": scouting_session_id,
            "biological_target_id": payload.biological_target_id,
            "sampling_method_id": payload.sampling_method_id,
            "observation_state": payload.observation_state,
            "observed_at": payload.observed_at,
            "longitude": payload.longitude,
            "latitude": payload.latitude,
            "evidence_metadata": json.dumps(
                payload.evidence_metadata,
                default=str,
            ),
            "notes_i18n": (
                json.dumps(payload.notes_i18n, ensure_ascii=False)
                if payload.notes_i18n is not None
                else None
            ),
            "user_id": user_id,
        },
    )

    for measurement in payload.measurements:
        await session.execute(
            text(
                """
                INSERT INTO tenant.observation_measurements (
                    organization_id,
                    id,
                    observation_id,
                    monitoring_metric_id,
                    numeric_value,
                    integer_value,
                    boolean_value,
                    ordinal_value,
                    sample_count,
                    unit_code_override
                )
                VALUES (
                    :organization_id,
                    :measurement_id,
                    :observation_id,
                    :monitoring_metric_id,
                    :numeric_value,
                    :integer_value,
                    :boolean_value,
                    :ordinal_value,
                    :sample_count,
                    :unit_code_override
                )
                """
            ),
            {
                "organization_id": organization_id,
                "measurement_id": uuid4(),
                "observation_id": observation_id,
                "monitoring_metric_id": measurement.monitoring_metric_id,
                "numeric_value": measurement.numeric_value,
                "integer_value": measurement.integer_value,
                "boolean_value": measurement.boolean_value,
                "ordinal_value": measurement.ordinal_value,
                "sample_count": measurement.sample_count,
                "unit_code_override": measurement.unit_code_override,
            },
        )

    return observation_id


async def list_scouting_sessions(
    session: AsyncSession,
    *,
    crop_cycle_id: UUID,
    limit: int,
    offset: int,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    scouting.id,
                    scouting.crop_cycle_id,
                    scouting.status,
                    scouting.started_at,
                    scouting.completed_at,
                    count(observation.id)::INTEGER AS observation_count,
                    count(observation.id) FILTER (
                        WHERE observation.observation_state = 'DETECTED'
                    )::INTEGER AS detected_count
                FROM tenant.scouting_sessions AS scouting
                LEFT JOIN tenant.scouting_observations AS observation
                  ON observation.organization_id = scouting.organization_id
                 AND observation.scouting_session_id = scouting.id
                WHERE scouting.crop_cycle_id = :crop_cycle_id
                GROUP BY
                    scouting.organization_id,
                    scouting.id,
                    scouting.crop_cycle_id,
                    scouting.status,
                    scouting.started_at,
                    scouting.completed_at
                ORDER BY scouting.started_at DESC
                LIMIT :limit
                OFFSET :offset
                """
            ),
            {
                "crop_cycle_id": crop_cycle_id,
                "limit": limit,
                "offset": offset,
            },
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def list_scouting_observations(
    session: AsyncSession,
    *,
    scouting_session_id: UUID,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    observation.id,
                    observation.scouting_session_id,
                    observation.biological_target_id,
                    observation.sampling_method_id,
                    observation.observation_state,
                    observation.observed_at,
                    CASE
                        WHEN observation.point_geometry IS NULL THEN NULL
                        ELSE ST_AsGeoJSON(observation.point_geometry)::JSONB
                    END AS point_geojson,
                    observation.evidence_metadata,
                    observation.notes_i18n,
                    COALESCE(
                        jsonb_agg(
                            jsonb_build_object(
                                'id', measurement.id,
                                'monitoring_metric_id', measurement.monitoring_metric_id,
                                'numeric_value', measurement.numeric_value,
                                'integer_value', measurement.integer_value,
                                'boolean_value', measurement.boolean_value,
                                'ordinal_value', measurement.ordinal_value,
                                'sample_count', measurement.sample_count,
                                'unit_code_override', measurement.unit_code_override
                            )
                            ORDER BY measurement.created_at
                        ) FILTER (WHERE measurement.id IS NOT NULL),
                        '[]'::JSONB
                    ) AS measurements
                FROM tenant.scouting_observations AS observation
                LEFT JOIN tenant.observation_measurements AS measurement
                  ON measurement.organization_id = observation.organization_id
                 AND measurement.observation_id = observation.id
                WHERE observation.scouting_session_id = :session_id
                GROUP BY
                    observation.organization_id,
                    observation.id,
                    observation.scouting_session_id,
                    observation.biological_target_id,
                    observation.sampling_method_id,
                    observation.observation_state,
                    observation.observed_at,
                    observation.point_geometry,
                    observation.evidence_metadata,
                    observation.notes_i18n
                ORDER BY observation.observed_at DESC
                """
            ),
            {"session_id": scouting_session_id},
        )
    ).mappings().all()
    return [dict(row) for row in rows]
