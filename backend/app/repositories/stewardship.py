from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import NotFoundError
from app.schemas.stewardship import RefugeAreaCreate, StewardshipPlanCreate


async def create_stewardship_plan(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    crop_cycle_id: UUID,
    payload: StewardshipPlanCreate,
) -> UUID:
    cycle = (
        await session.execute(
            text(
                """
                SELECT technology_stack_id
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
    ).mappings().one_or_none()
    if cycle is None:
        raise NotFoundError("Crop cycle not found")

    plan_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO tenant.field_stewardship_plans (
                organization_id,
                id,
                crop_cycle_id,
                technology_stack_id,
                stewardship_program_revision_id,
                status,
                summary,
                created_by
            )
            VALUES (
                :organization_id,
                :plan_id,
                :crop_cycle_id,
                :technology_stack_id,
                :revision_id,
                'DRAFT',
                CAST(:summary AS JSONB),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "plan_id": plan_id,
            "crop_cycle_id": crop_cycle_id,
            "technology_stack_id": payload.technology_stack_id,
            "revision_id": payload.stewardship_program_revision_id,
            "summary": json.dumps(payload.summary, default=str),
            "user_id": user_id,
        },
    )
    return plan_id


async def create_refuge_area(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    stewardship_plan_id: UUID,
    payload: RefugeAreaCreate,
) -> UUID:
    plan_exists = await session.scalar(
        text(
            """
            SELECT 1
            FROM tenant.field_stewardship_plans
            WHERE organization_id = :organization_id
              AND id = :plan_id
            """
        ),
        {
            "organization_id": organization_id,
            "plan_id": stewardship_plan_id,
        },
    )
    if plan_exists is None:
        raise NotFoundError("Stewardship plan not found")

    refuge_id = uuid4()
    await session.execute(
        text(
            """
            INSERT INTO spatial.refuge_areas (
                organization_id,
                id,
                stewardship_plan_id,
                refuge_type,
                linked_crop_cycle_id,
                cultivar_id,
                technology_stack_id,
                planting_date,
                geometry,
                source,
                declared_area_ha,
                calculated_area_ha,
                geometry_hash,
                validation_status,
                notes_i18n,
                created_by
            )
            VALUES (
                :organization_id,
                :refuge_id,
                :plan_id,
                CAST(:refuge_type AS spatial.refuge_type),
                :linked_crop_cycle_id,
                :cultivar_id,
                :technology_stack_id,
                :planting_date,
                ST_SetSRID(
                    ST_GeomFromGeoJSON(:geometry_geojson),
                    4326
                ),
                CAST(:source AS spatial.geometry_source),
                :declared_area_ha,
                1,
                repeat('0', 64),
                'PENDING',
                CAST(:notes_i18n AS JSONB),
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "refuge_id": refuge_id,
            "plan_id": stewardship_plan_id,
            "refuge_type": payload.refuge_type,
            "linked_crop_cycle_id": payload.linked_crop_cycle_id,
            "cultivar_id": payload.cultivar_id,
            "technology_stack_id": payload.technology_stack_id,
            "planting_date": payload.planting_date,
            "geometry_geojson": json.dumps(
                payload.geometry.geometry.model_dump(mode="json"),
                default=str,
            ),
            "source": payload.geometry.source,
            "declared_area_ha": payload.declared_area_ha,
            "notes_i18n": (
                json.dumps(payload.notes_i18n, ensure_ascii=False)
                if payload.notes_i18n is not None
                else None
            ),
            "user_id": user_id,
        },
    )
    return refuge_id


async def refresh_refuge_metrics(
    session: AsyncSession,
    *,
    organization_id: UUID,
    stewardship_plan_id: UUID,
) -> UUID:
    result = await session.execute(
        text(
            """
            SELECT spatial.refresh_refuge_metrics(
                :organization_id,
                :plan_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "plan_id": stewardship_plan_id,
        },
    )
    value = result.scalar_one()
    return value if isinstance(value, UUID) else UUID(str(value))


async def list_stewardship_status(
    session: AsyncSession,
    *,
    crop_cycle_id: UUID,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    stewardship_plan_id,
                    crop_cycle_id,
                    technology_stack_id,
                    status,
                    refuge_percentage,
                    minimum_distance_m,
                    spatial_status
                FROM tenant.stewardship_status_view
                WHERE crop_cycle_id = :crop_cycle_id
                ORDER BY stewardship_plan_id
                """
            ),
            {"crop_cycle_id": crop_cycle_id},
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def list_required_programs(
    session: AsyncSession,
    *,
    technology_stack_id: UUID,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    program.id AS stewardship_program_id,
                    program.code,
                    link.is_mandatory,
                    revision.id AS stewardship_program_revision_id,
                    revision.version_label,
                    revision.names_i18n,
                    revision.descriptions_i18n
                FROM catalog.technology_stack_stewardship_programs AS link
                JOIN catalog.stewardship_programs AS program
                  ON program.id = link.stewardship_program_id
                JOIN catalog.stewardship_program_revisions AS revision
                  ON revision.stewardship_program_id = program.id
                JOIN catalog.published_catalogs AS pointer
                  ON pointer.release_id = revision.catalog_release_id
                WHERE link.technology_stack_id = :technology_stack_id
                  AND revision.status = 'PUBLISHED'
                  AND (
                      link.valid_from IS NULL
                      OR link.valid_from <= CURRENT_DATE
                  )
                  AND (
                      link.valid_until IS NULL
                      OR link.valid_until >= CURRENT_DATE
                  )
                ORDER BY link.is_mandatory DESC, program.code
                """
            ),
            {"technology_stack_id": technology_stack_id},
        )
    ).mappings().all()
    return [dict(row) for row in rows]
