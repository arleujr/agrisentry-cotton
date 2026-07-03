from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import InvalidStateError, NotFoundError
from app.schemas.assessments import AssessmentCreate
from app.services.hashing import sha256_json


async def assert_crop_cycle_is_submittable(
    session: AsyncSession,
    *,
    crop_cycle_id: UUID,
) -> dict[str, Any]:
    cycle = (
        await session.execute(
            text(
                """
                SELECT
                    organization_id,
                    id,
                    crop_id,
                    cultivar_id,
                    technology_stack_id,
                    status,
                    planting_date,
                    emergence_at,
                    timezone,
                    cultivar_verification,
                    stack_verification
                FROM tenant.field_crop_cycles
                WHERE id = :crop_cycle_id
                """
            ),
            {"crop_cycle_id": crop_cycle_id},
        )
    ).mappings().one_or_none()

    if cycle is None:
        raise NotFoundError("Crop cycle not found")
    if cycle["status"] not in {"PLANNED", "ACTIVE"}:
        raise InvalidStateError(
            "Application assessments are only accepted for planned or active crop cycles",
            details={"crop_cycle_status": str(cycle["status"])},
        )
    return dict(cycle)


async def create_assessment(
    session: AsyncSession,
    *,
    organization_id: UUID,
    user_id: UUID,
    crop_cycle_id: UUID,
    payload: AssessmentCreate,
) -> tuple[UUID, str]:
    assessment_id = uuid4()
    request_document = payload.model_dump(
        mode="json",
        by_alias=True,
        exclude_none=True,
    )
    request_hash = sha256_json(
        {
            "crop_cycle_id": str(crop_cycle_id),
            "request": request_document,
        }
    )

    await session.execute(
        text(
            """
            INSERT INTO decision.application_assessments (
                organization_id,
                id,
                crop_cycle_id,
                biological_target_id,
                scouting_observation_id,
                requested_application_mode,
                planned_at,
                request_payload,
                request_hash_sha256,
                created_by
            )
            VALUES (
                :organization_id,
                :assessment_id,
                :crop_cycle_id,
                :biological_target_id,
                :scouting_observation_id,
                CAST(:application_mode AS catalog.application_mode),
                :planned_at,
                CAST(:request_payload AS JSONB),
                :request_hash,
                :user_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "assessment_id": assessment_id,
            "crop_cycle_id": crop_cycle_id,
            "biological_target_id": payload.biological_target_id,
            "scouting_observation_id": payload.scouting_observation_id,
            "application_mode": payload.application_mode,
            "planned_at": payload.planned_at,
            "request_payload": json.dumps(request_document, default=str),
            "request_hash": request_hash,
            "user_id": user_id,
        },
    )
    return assessment_id, request_hash


async def enqueue_assessment(
    session: AsyncSession,
    *,
    organization_id: UUID,
    assessment_id: UUID,
    user_id: UUID,
    correlation_id: str,
) -> UUID:
    result = await session.execute(
        text(
            """
            SELECT decision.enqueue_application_assessment(
                :organization_id,
                :assessment_id,
                :user_id,
                :correlation_id
            )
            """
        ),
        {
            "organization_id": organization_id,
            "assessment_id": assessment_id,
            "user_id": user_id,
            "correlation_id": correlation_id,
        },
    )
    return result.scalar_one()


async def get_assessment_status(
    session: AsyncSession,
    *,
    assessment_id: UUID,
) -> dict[str, Any]:
    row = (
        await session.execute(
            text(
                """
                SELECT
                    id AS assessment_id,
                    crop_cycle_id,
                    biological_target_id,
                    status,
                    final_decision,
                    decision_summary_i18n,
                    job_id,
                    job_status,
                    failure_code,
                    failure_message,
                    created_at,
                    completed_at
                FROM decision.assessment_status_view
                WHERE id = :assessment_id
                """
            ),
            {"assessment_id": assessment_id},
        )
    ).mappings().one_or_none()

    if row is None:
        raise NotFoundError("Assessment not found")
    return dict(row)


async def get_assessment_detail(
    session: AsyncSession,
    *,
    assessment_id: UUID,
) -> dict[str, Any]:
    assessment = (
        await session.execute(
            text(
                """
                SELECT
                    status_view.id AS assessment_id,
                    status_view.crop_cycle_id,
                    status_view.biological_target_id,
                    status_view.status,
                    status_view.final_decision,
                    status_view.decision_summary_i18n,
                    status_view.job_id,
                    status_view.job_status,
                    status_view.failure_code,
                    status_view.failure_message,
                    status_view.created_at,
                    status_view.completed_at,
                    source.request_payload,
                    source.normalized_input,
                    source.result_document
                FROM decision.assessment_status_view AS status_view
                JOIN decision.application_assessments AS source
                  ON source.organization_id = status_view.organization_id
                 AND source.id = status_view.id
                WHERE status_view.id = :assessment_id
                """
            ),
            {"assessment_id": assessment_id},
        )
    ).mappings().one_or_none()

    if assessment is None:
        raise NotFoundError("Assessment not found")

    candidate_rows = (
        await session.execute(
            text(
                """
                SELECT
                    candidate_id,
                    sequence_no,
                    candidate_type,
                    active_ingredient_id,
                    biological_agent_id,
                    control_action_id,
                    application_mode,
                    decision,
                    score,
                    summary_i18n,
                    checks
                FROM decision.assessment_candidate_view
                WHERE assessment_id = :assessment_id
                ORDER BY sequence_no
                """
            ),
            {"assessment_id": assessment_id},
        )
    ).mappings().all()

    result = dict(assessment)
    result["candidates"] = [dict(row) for row in candidate_rows]
    return result
