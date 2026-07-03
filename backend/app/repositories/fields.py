from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import NotFoundError
from app.schemas.fields import FieldBoundaryInput, FieldCreate, FieldUpdate


async def create_field(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    payload: FieldCreate,
) -> UUID:
    field_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO mipd.fields (
                id,
                organization_id,
                jurisdiction_code,
                crop_code,
                season_code,
                external_code,
                name,
                emergence_at,
                timezone,
                area_hectares,
                registration_status,
                description_i18n,
                metadata,
                created_by
            )
            VALUES (
                :field_id,
                :organization_id,
                :jurisdiction_code,
                'COTTON',
                'PERMANENT',
                :external_code,
                :name,
                NULL,
                :timezone,
                :declared_area_ha,
                'ACTIVE',
                CAST(:description_i18n AS JSONB),
                CAST(:metadata AS JSONB),
                :user_id
            )
            """
        ),
        {
            "field_id": field_id,
            "organization_id": organization_id,
            "jurisdiction_code": payload.jurisdiction_code,
            "external_code": payload.external_code,
            "name": payload.name,
            "timezone": payload.timezone,
            "declared_area_ha": payload.declared_area_ha,
            "description_i18n": (
                json.dumps(payload.description_i18n, ensure_ascii=False)
                if payload.description_i18n is not None
                else None
            ),
            "metadata": json.dumps(payload.metadata, ensure_ascii=False, default=str),
            "user_id": user_id,
        },
    )

    if payload.boundary is not None:
        await replace_field_boundary(
            session,
            organization_id=organization_id,
            user_id=user_id,
            field_id=field_id,
            boundary=payload.boundary,
        )

    return field_id


async def replace_field_boundary(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    field_id: UUID,
    boundary: FieldBoundaryInput,
) -> UUID:
    exists = await session.scalar(
        text(
            """
            SELECT 1
            FROM mipd.fields
            WHERE organization_id = :organization_id
              AND id = :field_id
              AND is_active
            """
        ),
        {"organization_id": organization_id, "field_id": field_id},
    )
    if exists is None:
        raise NotFoundError("Field not found")

    await session.execute(
        text(
            """
            UPDATE spatial.field_boundaries
            SET valid_until = CURRENT_TIMESTAMP
            WHERE organization_id = :organization_id
              AND field_id = :field_id
              AND valid_until IS NULL
            """
        ),
        {"organization_id": organization_id, "field_id": field_id},
    )

    boundary_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO spatial.field_boundaries (
                organization_id,
                id,
                field_id,
                geometry,
                source,
                source_metadata,
                valid_from,
                calculated_area_ha,
                geometry_hash,
                created_by
            )
            VALUES (
                :organization_id,
                :boundary_id,
                :field_id,
                ST_SetSRID(
                    ST_GeomFromGeoJSON(:geometry_geojson),
                    4326
                ),
                CAST(:source AS spatial.geometry_source),
                CAST(:source_metadata AS JSONB),
                CURRENT_TIMESTAMP,
                1,
                repeat('0', 64),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "boundary_id": boundary_id,
            "field_id": field_id,
            "geometry_geojson": json.dumps(
                boundary.geometry.model_dump(mode="json"),
                default=str,
            ),
            "source": boundary.source,
            "source_metadata": json.dumps(boundary.source_metadata, default=str),
            "user_id": user_id,
        },
    )
    return boundary_id


async def update_field(
    session: AsyncSession,
    *,
    organization_id: UUID,
    field_id: UUID,
    payload: FieldUpdate,
) -> None:
    values = payload.model_dump(exclude_unset=True)
    if not values:
        return

    column_map = {
        "name": "name",
        "external_code": "external_code",
        "timezone": "timezone",
        "declared_area_ha": "area_hectares",
        "registration_status": "registration_status",
        "description_i18n": "description_i18n",
        "metadata": "metadata",
    }
    json_fields = {"description_i18n", "metadata"}
    assignments: list[str] = []
    parameters: dict[str, Any] = {
        "organization_id": organization_id,
        "field_id": field_id,
    }

    for field_name, value in values.items():
        column_name = column_map[field_name]
        parameter_name = f"value_{field_name}"
        if field_name in json_fields:
            assignments.append(f"{column_name} = CAST(:{parameter_name} AS JSONB)")
            parameters[parameter_name] = (
                json.dumps(value, ensure_ascii=False, default=str)
                if value is not None
                else None
            )
        elif field_name == "registration_status":
            assignments.append(
                f"{column_name} = CAST(:{parameter_name} AS tenant.field_registration_status)"
            )
            parameters[parameter_name] = value
        else:
            assignments.append(f"{column_name} = :{parameter_name}")
            parameters[parameter_name] = value

    result = await session.execute(
        text(
            f"""
            UPDATE mipd.fields
            SET {', '.join(assignments)}
            WHERE organization_id = :organization_id
              AND id = :field_id
              AND is_active
            RETURNING id
            """
        ),
        parameters,
    )
    if result.scalar_one_or_none() is None:
        raise NotFoundError("Field not found")


async def list_fields(
    session: AsyncSession,
    *,
    limit: int,
    offset: int,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    id,
                    name,
                    external_code,
                    jurisdiction_code,
                    timezone,
                    registration_status,
                    description_i18n,
                    metadata,
                    declared_area_ha,
                    calculated_area_ha,
                    boundary_id,
                    boundary_geojson,
                    current_crop_cycle_id,
                    current_crop_id,
                    current_cultivar_id,
                    current_technology_stack_id,
                    current_season_code,
                    current_cycle_status
                FROM tenant.field_registry_view
                ORDER BY name
                LIMIT :limit
                OFFSET :offset
                """
            ),
            {"limit": limit, "offset": offset},
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def get_field(
    session: AsyncSession,
    *,
    field_id: UUID,
) -> dict[str, Any]:
    row = (
        await session.execute(
            text(
                """
                SELECT
                    id,
                    name,
                    external_code,
                    jurisdiction_code,
                    timezone,
                    registration_status,
                    description_i18n,
                    metadata,
                    declared_area_ha,
                    calculated_area_ha,
                    boundary_id,
                    boundary_geojson,
                    current_crop_cycle_id,
                    current_crop_id,
                    current_cultivar_id,
                    current_technology_stack_id,
                    current_season_code,
                    current_cycle_status
                FROM tenant.field_registry_view
                WHERE id = :field_id
                """
            ),
            {"field_id": field_id},
        )
    ).mappings().one_or_none()
    if row is None:
        raise NotFoundError("Field not found")
    return dict(row)
