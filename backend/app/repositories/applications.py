from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.schemas.applications import FieldApplicationCreate


async def create_field_application(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    crop_cycle_id: UUID,
    payload: FieldApplicationCreate,
) -> UUID:
    application_id = uuid4()

    await session.execute(
        text(
            """
            INSERT INTO tenant.field_applications (
                organization_id,
                id,
                crop_cycle_id,
                assessment_id,
                status,
                application_mode,
                planned_at,
                applied_at,
                treated_area_ha,
                weather_snapshot,
                equipment_snapshot,
                notes_i18n,
                created_by
            )
            VALUES (
                :organization_id,
                :application_id,
                :crop_cycle_id,
                :assessment_id,
                CAST(:status AS tenant.application_record_status),
                CAST(:application_mode AS catalog.application_mode),
                :planned_at,
                :applied_at,
                :treated_area_ha,
                CAST(:weather_snapshot AS JSONB),
                CAST(:equipment_snapshot AS JSONB),
                CAST(:notes_i18n AS JSONB),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "application_id": application_id,
            "crop_cycle_id": crop_cycle_id,
            "assessment_id": payload.assessment_id,
            "status": payload.status,
            "application_mode": payload.application_mode,
            "planned_at": payload.planned_at,
            "applied_at": payload.applied_at,
            "treated_area_ha": payload.treated_area_ha,
            "weather_snapshot": (
                json.dumps(payload.weather_snapshot)
                if payload.weather_snapshot is not None
                else None
            ),
            "equipment_snapshot": (
                json.dumps(payload.equipment_snapshot)
                if payload.equipment_snapshot is not None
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

    for index, component in enumerate(payload.components, start=1):
        await session.execute(
            text(
                """
                INSERT INTO tenant.application_components (
                    organization_id,
                    id,
                    field_application_id,
                    sequence_no,
                    component_type,
                    active_ingredient_id,
                    biological_agent_id,
                    registered_use_pattern_id,
                    external_component_code,
                    rate_metadata
                )
                VALUES (
                    :organization_id,
                    :component_id,
                    :application_id,
                    :sequence_no,
                    CAST(:component_type AS catalog.mixture_component_type),
                    :active_ingredient_id,
                    :biological_agent_id,
                    :registered_use_pattern_id,
                    :external_component_code,
                    CAST(:rate_metadata AS JSONB)
                )
                """
            ),
            {
                "organization_id": organization_id,
                "component_id": uuid4(),
                "application_id": application_id,
                "sequence_no": index,
                "component_type": component.component_type,
                "active_ingredient_id": component.active_ingredient_id,
                "biological_agent_id": component.biological_agent_id,
                "registered_use_pattern_id": component.registered_use_pattern_id,
                "external_component_code": component.external_component_code,
                "rate_metadata": json.dumps(component.rate_metadata, default=str),
            },
        )

    return application_id


async def list_field_applications(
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
                    id,
                    crop_cycle_id,
                    assessment_id,
                    status,
                    application_mode,
                    planned_at,
                    applied_at,
                    treated_area_ha,
                    components
                FROM tenant.application_history_view
                WHERE crop_cycle_id = :crop_cycle_id
                ORDER BY COALESCE(applied_at, planned_at) DESC NULLS LAST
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
