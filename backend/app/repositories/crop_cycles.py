from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import NotFoundError
from app.schemas.crop_cycles import CropCycleCreate, CropCycleUpdate


async def create_crop_cycle(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    payload: CropCycleCreate,
) -> UUID:
    cycle_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO tenant.field_crop_cycles (
                organization_id,
                id,
                field_id,
                crop_id,
                cultivar_id,
                technology_stack_id,
                season_code,
                status,
                planting_date,
                emergence_at,
                harvest_date,
                timezone,
                planned_population_ha,
                row_spacing_m,
                irrigated,
                notes_i18n,
                created_by
            )
            VALUES (
                :organization_id,
                :cycle_id,
                :field_id,
                :crop_id,
                :cultivar_id,
                :technology_stack_id,
                :season_code,
                CAST(:status AS tenant.crop_cycle_status),
                :planting_date,
                :emergence_at,
                :harvest_date,
                :timezone,
                :planned_population_ha,
                :row_spacing_m,
                :irrigated,
                CAST(:notes_i18n AS JSONB),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "cycle_id": cycle_id,
            "field_id": payload.field_id,
            "crop_id": payload.crop_id,
            "cultivar_id": payload.cultivar_id,
            "technology_stack_id": payload.technology_stack_id,
            "season_code": payload.season_code,
            "status": payload.status,
            "planting_date": payload.planting_date,
            "emergence_at": payload.emergence_at,
            "harvest_date": payload.harvest_date,
            "timezone": payload.timezone,
            "planned_population_ha": payload.planned_population_ha,
            "row_spacing_m": payload.row_spacing_m,
            "irrigated": payload.irrigated,
            "notes_i18n": (
                json.dumps(payload.notes_i18n, ensure_ascii=False)
                if payload.notes_i18n is not None
                else None
            ),
            "user_id": user_id,
        },
    )

    if payload.planting_area is not None:
        await session.execute(
            text(
                """
                INSERT INTO spatial.crop_cycle_planting_areas (
                    organization_id,
                    id,
                    crop_cycle_id,
                    geometry,
                    source,
                    source_metadata,
                    calculated_area_ha,
                    geometry_hash,
                    is_primary,
                    created_by
                )
                VALUES (
                    :organization_id,
                    :area_id,
                    :cycle_id,
                    ST_SetSRID(
                        ST_GeomFromGeoJSON(:geometry_geojson),
                        4326
                    ),
                    CAST(:source AS spatial.geometry_source),
                    CAST(:source_metadata AS JSONB),
                    1,
                    repeat('0', 64),
                    TRUE,
                    :user_id
                )
                """
            ),
            {
                "organization_id": organization_id,
                "area_id": uuid4(),
                "cycle_id": cycle_id,
                "geometry_geojson": json.dumps(
                    payload.planting_area.geometry.model_dump(mode="json"),
                    default=str,
                ),
                "source": payload.planting_area.source,
                "source_metadata": json.dumps(
                    payload.planting_area.source_metadata,
                    default=str,
                ),
                "user_id": user_id,
            },
        )

    return cycle_id


async def update_crop_cycle(
    session: AsyncSession,
    *,
    organization_id: UUID,
    cycle_id: UUID,
    payload: CropCycleUpdate,
) -> None:
    values = payload.model_dump(exclude_unset=True)
    if not values:
        return

    allowed_columns = {
        "cultivar_id",
        "technology_stack_id",
        "status",
        "planting_date",
        "emergence_at",
        "harvest_date",
        "planned_population_ha",
        "row_spacing_m",
        "irrigated",
        "notes_i18n",
    }
    assignments: list[str] = []
    parameters: dict[str, Any] = {
        "organization_id": organization_id,
        "cycle_id": cycle_id,
    }
    for key, value in values.items():
        if key not in allowed_columns:
            continue
        parameter = f"value_{key}"
        if key == "status":
            assignments.append(
                f"status = CAST(:{parameter} AS tenant.crop_cycle_status)"
            )
        elif key == "notes_i18n":
            assignments.append(f"notes_i18n = CAST(:{parameter} AS JSONB)")
            value = (
                json.dumps(value, ensure_ascii=False)
                if value is not None
                else None
            )
        else:
            assignments.append(f"{key} = :{parameter}")
        parameters[parameter] = value

    result = await session.execute(
        text(
            f"""
            UPDATE tenant.field_crop_cycles
            SET {', '.join(assignments)}
            WHERE organization_id = :organization_id
              AND id = :cycle_id
            RETURNING id
            """
        ),
        parameters,
    )
    if result.scalar_one_or_none() is None:
        raise NotFoundError("Crop cycle not found")


async def list_crop_cycles(
    session: AsyncSession,
    *,
    field_id: UUID | None,
    limit: int,
    offset: int,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    cycle.id,
                    cycle.field_id,
                    cycle.crop_id,
                    cycle.cultivar_id,
                    cycle.technology_stack_id,
                    cycle.season_code,
                    cycle.status,
                    cycle.planting_date,
                    cycle.emergence_at,
                    cycle.harvest_date,
                    cycle.timezone,
                    cycle.cultivar_verification,
                    cycle.stack_verification,
                    CASE
                        WHEN cycle.emergence_at IS NULL THEN NULL
                        ELSE CURRENT_DATE
                             - (cycle.emergence_at AT TIME ZONE cycle.timezone)::DATE
                    END AS dae
                FROM tenant.field_crop_cycles AS cycle
                WHERE (
                 CAST(:field_id AS UUID) IS NULL
                 OR cycle.field_id = CAST(:field_id AS UUID)
                )             
                ORDER BY cycle.created_at DESC
                LIMIT :limit
                OFFSET :offset
                """
            ),
            {"field_id": field_id, "limit": limit, "offset": offset},
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def get_crop_cycle(
    session: AsyncSession,
    *,
    cycle_id: UUID,
) -> dict[str, Any]:
    row = (
        await session.execute(
            text(
                """
                SELECT
                    cycle.id,
                    cycle.field_id,
                    cycle.crop_id,
                    cycle.cultivar_id,
                    cycle.technology_stack_id,
                    cycle.season_code,
                    cycle.status,
                    cycle.planting_date,
                    cycle.emergence_at,
                    cycle.harvest_date,
                    cycle.timezone,
                    cycle.cultivar_verification,
                    cycle.stack_verification,
                    CASE
                        WHEN cycle.emergence_at IS NULL THEN NULL
                        ELSE CURRENT_DATE
                             - (cycle.emergence_at AT TIME ZONE cycle.timezone)::DATE
                    END AS dae
                FROM tenant.field_crop_cycles AS cycle
                WHERE cycle.id = :cycle_id
                """
            ),
            {"cycle_id": cycle_id},
        )
    ).mappings().one_or_none()
    if row is None:
        raise NotFoundError("Crop cycle not found")
    return dict(row)
