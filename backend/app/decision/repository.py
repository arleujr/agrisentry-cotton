from __future__ import annotations

import json
from datetime import datetime
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.decision.models import (
    AssessmentInput,
    Candidate,
    CandidateComponent,
    CandidateType,
)
from app.errors import NotFoundError


async def load_assessment_input(
    session: AsyncSession,
    *,
    organization_id: UUID,
    assessment_id: UUID,
    job_id: UUID,
) -> AssessmentInput:
    row = (
        await session.execute(
            text(
                """
                SELECT
                    assessment.organization_id,
                    assessment.id AS assessment_id,
                    assessment.created_by,
                    assessment.crop_cycle_id,
                    cycle.field_id,
                    cycle.crop_id,
                    cycle.cultivar_id,
                    cycle.technology_stack_id,
                    assessment.biological_target_id,
                    assessment.scouting_observation_id,
                    assessment.requested_application_mode,
                    assessment.planned_at,
                    assessment.request_payload,
                    assessment.status,
                    cycle.status AS cycle_status,
                    cycle.cultivar_verification,
                    cycle.stack_verification,
                    field.jurisdiction_code,
                    CASE
                        WHEN cycle.emergence_at IS NULL THEN NULL
                        ELSE (
                            (
                                COALESCE(
                                    assessment.planned_at,
                                    CURRENT_TIMESTAMP
                                ) AT TIME ZONE cycle.timezone
                            )::DATE
                            -
                            (
                                cycle.emergence_at AT TIME ZONE cycle.timezone
                            )::DATE
                        )
                    END AS dae,
                    cycle.timezone
                FROM decision.application_assessments AS assessment
                JOIN tenant.field_crop_cycles AS cycle
                  ON cycle.organization_id = assessment.organization_id
                 AND cycle.id = assessment.crop_cycle_id
                JOIN mipd.fields AS field
                  ON field.id = cycle.field_id
                WHERE assessment.organization_id = :organization_id
                  AND assessment.id = :assessment_id
                  AND assessment.job_id = :job_id
                FOR UPDATE OF assessment
                """
            ),
            {
                "organization_id": organization_id,
                "assessment_id": assessment_id,
                "job_id": job_id,
            },
        )
    ).mappings().one_or_none()

    if row is None:
        raise NotFoundError("Assessment input was not found")

    request_payload = row["request_payload"]
    if isinstance(request_payload, str):
        request_payload = json.loads(request_payload)

    return AssessmentInput(
        organization_id=row["organization_id"],
        assessment_id=row["assessment_id"],
        job_id=job_id,
        created_by=row["created_by"],
        crop_cycle_id=row["crop_cycle_id"],
        field_id=row["field_id"],
        crop_id=row["crop_id"],
        cultivar_id=row["cultivar_id"],
        technology_stack_id=row["technology_stack_id"],
        biological_target_id=row["biological_target_id"],
        scouting_observation_id=row["scouting_observation_id"],
        requested_application_mode=(
            str(row["requested_application_mode"])
            if row["requested_application_mode"] is not None
            else None
        ),
        planned_at=row["planned_at"],
        request_payload=dict(request_payload),
        status=str(row["status"]),
        cycle_status=str(row["cycle_status"]),
        cultivar_verification=str(row["cultivar_verification"]),
        stack_verification=str(row["stack_verification"]),
        jurisdiction_code=row["jurisdiction_code"],
        dae=row["dae"],
        timezone=row["timezone"],
    )


async def mark_assessment_running(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> None:
    normalized_input = {
        "crop_cycle_id": str(context.crop_cycle_id),
        "field_id": str(context.field_id),
        "crop_id": str(context.crop_id),
        "cultivar_id": str(context.cultivar_id) if context.cultivar_id else None,
        "technology_stack_id": (
            str(context.technology_stack_id)
            if context.technology_stack_id
            else None
        ),
        "biological_target_id": str(context.biological_target_id),
        "application_mode": context.requested_application_mode,
        "planned_at": (
            context.planned_at.isoformat()
            if context.planned_at is not None
            else None
        ),
        "dae": context.dae,
        "jurisdiction_code": context.jurisdiction_code,
    }
    await session.execute(
        text(
            """
            UPDATE decision.application_assessments
            SET
                status = 'RUNNING',
                normalized_input = CAST(:normalized_input AS JSONB),
                updated_at = CURRENT_TIMESTAMP
            WHERE organization_id = :organization_id
              AND id = :assessment_id
              AND status = 'QUEUED'
            """
        ),
        {
            "organization_id": context.organization_id,
            "assessment_id": context.assessment_id,
            "normalized_input": json.dumps(normalized_input, default=str),
        },
    )


async def discover_catalog_candidates(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> list[Candidate]:
    candidates: list[Candidate] = []
    sequence_no = 1
    mode = context.requested_application_mode

    chemical_rows = (
        await session.execute(
            text(
                """
                SELECT DISTINCT ON (
                    ingredient.id,
                    use_pattern.application_mode
                )
                    ingredient.id AS active_ingredient_id,
                    use_pattern.id AS use_pattern_id,
                    use_pattern.application_mode,
                    use_pattern.dae_start,
                    use_pattern.dae_end,
                    use_pattern.maximum_applications,
                    use_pattern.minimum_interval_days,
                    use_pattern.preharvest_interval_days,
                    use_pattern.source_document_id,
                    label.id AS label_version_id
                FROM catalog.registered_use_patterns AS use_pattern
                JOIN catalog.label_versions AS label
                  ON label.id = use_pattern.label_version_id
                JOIN catalog.product_registrations AS registration
                  ON registration.id = label.product_registration_id
                JOIN catalog.product_active_ingredients AS link
                  ON link.product_formulation_id =
                     use_pattern.product_formulation_id
                JOIN catalog.active_ingredients AS ingredient
                  ON ingredient.id = link.active_ingredient_id
                WHERE use_pattern.crop_id = :crop_id
                  AND (
                      use_pattern.biological_target_id IS NULL
                      OR use_pattern.biological_target_id =
                         :biological_target_id
                  )
                  AND (
                      :application_mode IS NULL
                      OR use_pattern.application_mode =
                         CAST(:application_mode AS catalog.application_mode)
                  )
                  AND use_pattern.status = 'PUBLISHED'
                  AND label.status = 'PUBLISHED'
                  AND registration.status = 'ACTIVE'
                  AND ingredient.is_active
                  AND (
                      use_pattern.valid_from IS NULL
                      OR use_pattern.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      use_pattern.valid_until IS NULL
                      OR use_pattern.valid_until > CURRENT_TIMESTAMP
                  )
                  AND (
                      label.effective_from IS NULL
                      OR label.effective_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      label.effective_until IS NULL
                      OR label.effective_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    ingredient.id,
                    use_pattern.application_mode,
                    use_pattern.valid_from DESC NULLS LAST
                LIMIT 100
                """
            ),
            {
                "crop_id": context.crop_id,
                "biological_target_id": context.biological_target_id,
                "application_mode": mode,
            },
        )
    ).mappings().all()

    for row in chemical_rows:
        candidates.append(
            Candidate(
                id=uuid4(),
                sequence_no=sequence_no,
                candidate_type=CandidateType.ACTIVE_INGREDIENT,
                active_ingredient_id=row["active_ingredient_id"],
                application_mode=str(row["application_mode"]),
                source_use_pattern_id=row["use_pattern_id"],
                source_label_version_id=row["label_version_id"],
                source_document_id=row["source_document_id"],
                source_metadata={
                    "dae_start": row["dae_start"],
                    "dae_end": row["dae_end"],
                    "maximum_applications": row["maximum_applications"],
                    "minimum_interval_days": row["minimum_interval_days"],
                    "preharvest_interval_days": row["preharvest_interval_days"],
                },
            )
        )
        sequence_no += 1

    biological_rows = (
        await session.execute(
            text(
                """
                SELECT DISTINCT ON (
                    agent.id,
                    use_pattern.application_mode
                )
                    agent.id AS biological_agent_id,
                    use_pattern.id AS use_pattern_id,
                    use_pattern.application_mode,
                    use_pattern.dae_start,
                    use_pattern.dae_end,
                    use_pattern.maximum_applications,
                    use_pattern.minimum_interval_days,
                    use_pattern.preharvest_interval_days,
                    use_pattern.source_document_id,
                    label.id AS label_version_id
                FROM catalog.registered_use_patterns AS use_pattern
                JOIN catalog.label_versions AS label
                  ON label.id = use_pattern.label_version_id
                JOIN catalog.product_registrations AS registration
                  ON registration.id = label.product_registration_id
                JOIN catalog.product_biological_agents AS link
                  ON link.product_formulation_id =
                     use_pattern.product_formulation_id
                JOIN agronomy.biological_control_agents AS agent
                  ON agent.id = link.biological_agent_id
                WHERE use_pattern.crop_id = :crop_id
                  AND (
                      use_pattern.biological_target_id IS NULL
                      OR use_pattern.biological_target_id =
                         :biological_target_id
                  )
                  AND (
                      :application_mode IS NULL
                      OR use_pattern.application_mode =
                         CAST(:application_mode AS catalog.application_mode)
                  )
                  AND use_pattern.status = 'PUBLISHED'
                  AND label.status = 'PUBLISHED'
                  AND registration.status = 'ACTIVE'
                  AND agent.is_active
                  AND (
                      use_pattern.valid_from IS NULL
                      OR use_pattern.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      use_pattern.valid_until IS NULL
                      OR use_pattern.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    agent.id,
                    use_pattern.application_mode,
                    use_pattern.valid_from DESC NULLS LAST
                LIMIT 50
                """
            ),
            {
                "crop_id": context.crop_id,
                "biological_target_id": context.biological_target_id,
                "application_mode": mode,
            },
        )
    ).mappings().all()

    for row in biological_rows:
        candidates.append(
            Candidate(
                id=uuid4(),
                sequence_no=sequence_no,
                candidate_type=CandidateType.BIOLOGICAL_AGENT,
                biological_agent_id=row["biological_agent_id"],
                application_mode=str(row["application_mode"]),
                source_use_pattern_id=row["use_pattern_id"],
                source_label_version_id=row["label_version_id"],
                source_document_id=row["source_document_id"],
                source_metadata={
                    "dae_start": row["dae_start"],
                    "dae_end": row["dae_end"],
                    "maximum_applications": row["maximum_applications"],
                    "minimum_interval_days": row["minimum_interval_days"],
                    "preharvest_interval_days": row["preharvest_interval_days"],
                },
            )
        )
        sequence_no += 1

    integrated_rows = (
        await session.execute(
            text(
                """
                SELECT DISTINCT ON (action.id)
                    action.id AS control_action_id,
                    rule.id AS control_rule_id,
                    rule.rule_effect,
                    rule.efficacy_level,
                    rule.conditions_i18n,
                    rule.rationale_i18n,
                    rule.source_document_id,
                    method.method_type
                FROM agronomy.target_crop_relations AS relation
                JOIN agronomy.target_control_rules AS rule
                  ON rule.target_crop_relation_id = relation.id
                JOIN agronomy.control_actions AS action
                  ON action.id = rule.control_action_id
                JOIN agronomy.control_methods AS method
                  ON method.id = action.control_method_id
                WHERE relation.biological_target_id =
                      :biological_target_id
                  AND relation.crop_id = :crop_id
                  AND (
                      relation.jurisdiction_code IS NULL
                      OR relation.jurisdiction_code =
                         :jurisdiction_code
                  )
                  AND method.method_type <> 'CHEMICAL'
                  AND rule.status = 'PUBLISHED'
                  AND action.is_active
                  AND method.is_active
                  AND (
                      rule.valid_from IS NULL
                      OR rule.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      rule.valid_until IS NULL
                      OR rule.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    action.id,
                    rule.valid_from DESC NULLS LAST
                LIMIT 50
                """
            ),
            {
                "biological_target_id": context.biological_target_id,
                "crop_id": context.crop_id,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().all()

    for row in integrated_rows:
        candidates.append(
            Candidate(
                id=uuid4(),
                sequence_no=sequence_no,
                candidate_type=CandidateType.CONTROL_ACTION,
                control_action_id=row["control_action_id"],
                application_mode=None,
                source_control_rule_id=row["control_rule_id"],
                source_document_id=row["source_document_id"],
                source_metadata={
                    "rule_effect": str(row["rule_effect"]),
                    "efficacy_level": str(row["efficacy_level"]),
                    "conditions_i18n": row["conditions_i18n"],
                    "rationale_i18n": row["rationale_i18n"],
                    "method_type": str(row["method_type"]),
                },
            )
        )
        sequence_no += 1

    return candidates


def append_requested_candidates(
    *,
    context: AssessmentInput,
    candidates: list[Candidate],
) -> list[Candidate]:
    existing = {
        (
            candidate.candidate_type,
            candidate.active_ingredient_id,
            candidate.biological_agent_id,
            candidate.control_action_id,
            candidate.application_mode,
        )
        for candidate in candidates
    }
    sequence_no = len(candidates) + 1

    for requested in context.request_payload.get("requested_candidates", []):
        active_id = (
            UUID(requested["active_ingredient_id"])
            if requested.get("active_ingredient_id")
            else None
        )
        agent_id = (
            UUID(requested["biological_agent_id"])
            if requested.get("biological_agent_id")
            else None
        )
        action_id = (
            UUID(requested["control_action_id"])
            if requested.get("control_action_id")
            else None
        )
        if active_id:
            candidate_type = CandidateType.ACTIVE_INGREDIENT
        elif agent_id:
            candidate_type = CandidateType.BIOLOGICAL_AGENT
        else:
            candidate_type = CandidateType.CONTROL_ACTION

        mode = requested.get("application_mode") or context.requested_application_mode
        identity = (candidate_type, active_id, agent_id, action_id, mode)
        if identity in existing:
            continue

        candidates.append(
            Candidate(
                id=uuid4(),
                sequence_no=sequence_no,
                candidate_type=candidate_type,
                active_ingredient_id=active_id,
                biological_agent_id=agent_id,
                control_action_id=action_id,
                application_mode=mode,
                source_metadata={"requested_explicitly": True},
            )
        )
        existing.add(identity)
        sequence_no += 1

    for mixture in context.request_payload.get("requested_mixtures", []):
        components: list[CandidateComponent] = []
        for component in mixture.get("components", []):
            components.append(
                CandidateComponent(
                    component_type=(
                        "ACTIVE_INGREDIENT"
                        if component.get("active_ingredient_id")
                        else (
                            "BIOLOGICAL_AGENT"
                            if component.get("biological_agent_id")
                            else "OTHER"
                        )
                    ),
                    active_ingredient_id=(
                        UUID(component["active_ingredient_id"])
                        if component.get("active_ingredient_id")
                        else None
                    ),
                    biological_agent_id=(
                        UUID(component["biological_agent_id"])
                        if component.get("biological_agent_id")
                        else None
                    ),
                    external_component_code=component.get(
                        "external_component_code"
                    ),
                )
            )
        candidates.append(
            Candidate(
                id=uuid4(),
                sequence_no=sequence_no,
                candidate_type=CandidateType.MIXTURE,
                application_mode=(
                    mixture.get("application_mode")
                    or context.requested_application_mode
                ),
                source_metadata={"requested_explicitly": True},
                components=components,
            )
        )
        sequence_no += 1

    return candidates[:200]


async def load_trait_compatibility(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    active_ingredient_id: UUID,
) -> dict[str, Any] | None:
    if context.technology_stack_id is None:
        return None

    row = (
        await session.execute(
            text(
                """
                SELECT
                    compatibility.id,
                    compatibility.compatibility_status,
                    compatibility.evidence_level,
                    compatibility.rationale_i18n,
                    compatibility.source_document_id,
                    compatibility.content_hash_sha256
                FROM catalog.technology_stack_traits AS stack_trait
                JOIN catalog.trait_active_ingredient_compatibilities
                    AS compatibility
                  ON compatibility.trait_id = stack_trait.trait_id
                WHERE stack_trait.technology_stack_id =
                      :technology_stack_id
                  AND compatibility.active_ingredient_id =
                      :active_ingredient_id
                  AND compatibility.status = 'PUBLISHED'
                  AND (
                      compatibility.jurisdiction_code IS NULL
                      OR compatibility.jurisdiction_code =
                         :jurisdiction_code
                  )
                  AND compatibility.valid_from <= CURRENT_TIMESTAMP
                  AND (
                      compatibility.valid_until IS NULL
                      OR compatibility.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    CASE compatibility.compatibility_status
                        WHEN 'NOT_COMPATIBLE' THEN 4
                        WHEN 'UNKNOWN' THEN 3
                        WHEN 'PARTIALLY_COMPATIBLE' THEN 2
                        WHEN 'COMPATIBLE' THEN 1
                    END DESC,
                    compatibility.evidence_level DESC NULLS LAST
                LIMIT 1
                """
            ),
            {
                "technology_stack_id": context.technology_stack_id,
                "active_ingredient_id": active_ingredient_id,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().one_or_none()
    return dict(row) if row else None


async def load_stack_application_rule(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    active_ingredient_id: UUID,
    application_mode: str | None,
) -> dict[str, Any] | None:
    if context.technology_stack_id is None or application_mode is None:
        return None

    row = (
        await session.execute(
            text(
                """
                SELECT
                    rule.id,
                    rule.rule_effect,
                    rule.application_mode,
                    rule.dae_start,
                    rule.dae_end,
                    rule.requires_shield,
                    rule.requires_directed_spray,
                    rule.allows_crop_contact,
                    rule.maximum_applications,
                    rule.minimum_interval_days,
                    rule.conditions_i18n,
                    rule.warnings_i18n,
                    rule.source_document_id,
                    rule.content_hash_sha256
                FROM catalog.technology_stack_application_rules AS rule
                WHERE rule.technology_stack_id =
                      :technology_stack_id
                  AND rule.active_ingredient_id =
                      :active_ingredient_id
                  AND rule.crop_id = :crop_id
                  AND rule.application_mode =
                      CAST(:application_mode AS catalog.application_mode)
                  AND rule.status = 'PUBLISHED'
                  AND (
                      rule.jurisdiction_code IS NULL
                      OR rule.jurisdiction_code = :jurisdiction_code
                  )
                  AND rule.valid_from <= CURRENT_TIMESTAMP
                  AND (
                      rule.valid_until IS NULL
                      OR rule.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    CASE rule.rule_effect
                        WHEN 'UNKNOWN' THEN 5
                        WHEN 'PROHIBIT' THEN 4
                        WHEN 'RESTRICT' THEN 3
                        WHEN 'ALLOW_WITH_CONDITIONS' THEN 2
                        WHEN 'ALLOW' THEN 1
                    END DESC,
                    rule.valid_from DESC
                LIMIT 1
                """
            ),
            {
                "technology_stack_id": context.technology_stack_id,
                "active_ingredient_id": active_ingredient_id,
                "crop_id": context.crop_id,
                "application_mode": application_mode,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().one_or_none()
    return dict(row) if row else None


async def load_mixture_rules(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    rule.id,
                    rule.effect,
                    rule.severity_rank,
                    rule.rationale_i18n,
                    rule.mitigation_i18n,
                    rule.source_document_id,
                    rule.content_hash_sha256,
                    component.sequence_no,
                    component.component_type,
                    component.component_role,
                    component.active_ingredient_id,
                    component.biological_agent_id,
                    component.external_component_code
                FROM catalog.mixture_rules AS rule
                JOIN catalog.mixture_rule_components AS component
                  ON component.mixture_rule_id = rule.id
                WHERE rule.status = 'PUBLISHED'
                  AND (
                      rule.crop_id IS NULL
                      OR rule.crop_id = :crop_id
                  )
                  AND (
                      rule.cultivar_id IS NULL
                      OR rule.cultivar_id = :cultivar_id
                  )
                  AND (
                      rule.technology_stack_id IS NULL
                      OR rule.technology_stack_id =
                         :technology_stack_id
                  )
                  AND (
                      rule.application_mode IS NULL
                      OR rule.application_mode =
                         CAST(:application_mode AS catalog.application_mode)
                  )
                  AND (
                      rule.jurisdiction_code IS NULL
                      OR rule.jurisdiction_code = :jurisdiction_code
                  )
                  AND (
                      rule.valid_from IS NULL
                      OR rule.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      rule.valid_until IS NULL
                      OR rule.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    rule.severity_rank DESC,
                    rule.id,
                    component.sequence_no
                """
            ),
            {
                "crop_id": context.crop_id,
                "cultivar_id": context.cultivar_id,
                "technology_stack_id": context.technology_stack_id,
                "application_mode": context.requested_application_mode,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().all()

    grouped: dict[UUID, dict[str, Any]] = {}
    for row in rows:
        rule_id = row["id"]
        target = grouped.setdefault(
            rule_id,
            {
                "id": rule_id,
                "effect": str(row["effect"]),
                "severity_rank": row["severity_rank"],
                "rationale_i18n": row["rationale_i18n"],
                "mitigation_i18n": row["mitigation_i18n"],
                "source_document_id": row["source_document_id"],
                "content_hash_sha256": row["content_hash_sha256"],
                "components": [],
            },
        )
        target["components"].append(
            {
                "component_type": str(row["component_type"]),
                "component_role": str(row["component_role"]),
                "active_ingredient_id": row["active_ingredient_id"],
                "biological_agent_id": row["biological_agent_id"],
                "external_component_code": row["external_component_code"],
            }
        )
    return list(grouped.values())


async def load_application_history_state(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    candidate: Candidate,
) -> dict[str, Any]:
    ingredient_ids = [
        candidate.active_ingredient_id
    ] if candidate.active_ingredient_id else [
        component.active_ingredient_id
        for component in candidate.components
        if component.active_ingredient_id is not None
    ]
    if not ingredient_ids:
        return {"application_count": 0, "last_applied_at": None}

    row = (
        await session.execute(
            text(
                """
                SELECT
                    count(DISTINCT application.id) AS application_count,
                    max(application.applied_at) AS last_applied_at
                FROM tenant.field_applications AS application
                JOIN tenant.application_components AS component
                  ON component.organization_id =
                     application.organization_id
                 AND component.field_application_id = application.id
                WHERE application.organization_id = :organization_id
                  AND application.crop_cycle_id = :crop_cycle_id
                  AND application.status = 'COMPLETED'
                  AND component.active_ingredient_id =
                      ANY(CAST(:ingredient_ids AS UUID[]))
                """
            ),
            {
                "organization_id": context.organization_id,
                "crop_cycle_id": context.crop_cycle_id,
                "ingredient_ids": ingredient_ids,
            },
        )
    ).mappings().one()
    return dict(row)


async def load_stewardship_state(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> dict[str, Any]:
    if context.technology_stack_id is None:
        return {
            "required_programs": 0,
            "plan_status": None,
            "refuge_percentage": None,
            "minimum_distance_m": None,
            "spatial_status": None,
            "rules": [],
        }

    required_programs = (
        await session.execute(
            text(
                """
                SELECT count(*)
                FROM catalog.technology_stack_stewardship_programs AS link
                WHERE link.technology_stack_id = :technology_stack_id
                  AND link.is_mandatory
                  AND (
                      link.valid_from IS NULL
                      OR link.valid_from <= CURRENT_DATE
                  )
                  AND (
                      link.valid_until IS NULL
                      OR link.valid_until >= CURRENT_DATE
                  )
                """
            ),
            {"technology_stack_id": context.technology_stack_id},
        )
    ).scalar_one()

    plan = (
        await session.execute(
            text(
                """
                SELECT
                    status,
                    refuge_percentage,
                    minimum_distance_m,
                    spatial_status,
                    stewardship_plan_id
                FROM tenant.stewardship_status_view
                WHERE crop_cycle_id = :crop_cycle_id
                  AND technology_stack_id = :technology_stack_id
                ORDER BY calculated_at DESC NULLS LAST
                LIMIT 1
                """
            ),
            {
                "crop_cycle_id": context.crop_cycle_id,
                "technology_stack_id": context.technology_stack_id,
            },
        )
    ).mappings().one_or_none()

    rules = (
        await session.execute(
            text(
                """
                SELECT
                    rule.id,
                    rule.rule_type,
                    rule.rule_effect,
                    rule.severity_rank,
                    rule.minimum_percentage,
                    rule.maximum_distance_meters,
                    rule.message_i18n,
                    rule.source_document_id
                FROM tenant.field_stewardship_plans AS plan
                JOIN catalog.stewardship_rules AS rule
                  ON rule.stewardship_program_revision_id =
                     plan.stewardship_program_revision_id
                WHERE plan.organization_id = :organization_id
                  AND plan.crop_cycle_id = :crop_cycle_id
                ORDER BY rule.severity_rank DESC
                """
            ),
            {
                "organization_id": context.organization_id,
                "crop_cycle_id": context.crop_cycle_id,
            },
        )
    ).mappings().all()

    return {
        "required_programs": int(required_programs),
        "plan_status": str(plan["status"]) if plan else None,
        "refuge_percentage": plan["refuge_percentage"] if plan else None,
        "minimum_distance_m": plan["minimum_distance_m"] if plan else None,
        "spatial_status": str(plan["spatial_status"]) if plan and plan["spatial_status"] else None,
        "stewardship_plan_id": plan["stewardship_plan_id"] if plan else None,
        "rules": [dict(row) for row in rules],
    }


async def load_carryover_conflicts(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    rule.id AS residual_rule_id,
                    rule.active_ingredient_id,
                    previous_cycle.id AS previous_crop_cycle_id,
                    application.id AS field_application_id,
                    application.applied_at,
                    rule.minimum_interval_days,
                    (
                        (
                            COALESCE(
                                context_assessment.planned_at,
                                CURRENT_TIMESTAMP
                            )::DATE
                            - application.applied_at::DATE
                        )
                    ) AS elapsed_days,
                    rule.warning_i18n,
                    rule.source_document_id
                FROM tenant.field_crop_cycles AS current_cycle
                JOIN decision.application_assessments AS context_assessment
                  ON context_assessment.organization_id =
                     current_cycle.organization_id
                 AND context_assessment.id = :assessment_id
                JOIN tenant.field_crop_cycles AS previous_cycle
                  ON previous_cycle.organization_id =
                     current_cycle.organization_id
                 AND previous_cycle.field_id = current_cycle.field_id
                 AND previous_cycle.id <> current_cycle.id
                JOIN tenant.field_applications AS application
                  ON application.organization_id =
                     previous_cycle.organization_id
                 AND application.crop_cycle_id = previous_cycle.id
                 AND application.status = 'COMPLETED'
                 AND application.applied_at IS NOT NULL
                JOIN tenant.application_components AS component
                  ON component.organization_id =
                     application.organization_id
                 AND component.field_application_id = application.id
                 AND component.active_ingredient_id IS NOT NULL
                JOIN catalog.residual_effect_rules AS rule
                  ON rule.active_ingredient_id =
                     component.active_ingredient_id
                 AND rule.next_crop_id = current_cycle.crop_id
                 AND (
                     rule.source_crop_id IS NULL
                     OR rule.source_crop_id = previous_cycle.crop_id
                 )
                WHERE current_cycle.organization_id =
                      :organization_id
                  AND current_cycle.id = :crop_cycle_id
                  AND rule.status = 'PUBLISHED'
                  AND (
                      rule.jurisdiction_code IS NULL
                      OR rule.jurisdiction_code =
                         :jurisdiction_code
                  )
                  AND (
                      rule.valid_from IS NULL
                      OR rule.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      rule.valid_until IS NULL
                      OR rule.valid_until > CURRENT_TIMESTAMP
                  )
                  AND (
                      COALESCE(
                          context_assessment.planned_at,
                          CURRENT_TIMESTAMP
                      )::DATE
                      - application.applied_at::DATE
                  ) < rule.minimum_interval_days
                ORDER BY application.applied_at DESC
                """
            ),
            {
                "assessment_id": context.assessment_id,
                "organization_id": context.organization_id,
                "crop_cycle_id": context.crop_cycle_id,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def load_bt_target_profile(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> dict[str, Any] | None:
    if context.technology_stack_id is None:
        return None

    row = (
        await session.execute(
            text(
                """
                SELECT
                    profile.id,
                    profile.protection_level,
                    profile.monitoring_required,
                    profile.adjusts_action_threshold,
                    profile.threshold_rule_id,
                    profile.regional_notes_i18n,
                    profile.source_document_id,
                    profile.content_hash_sha256
                FROM agronomy.target_crop_relations AS relation
                JOIN catalog.technology_stack_target_protection_profiles
                    AS profile
                  ON profile.target_crop_relation_id = relation.id
                WHERE relation.biological_target_id =
                      :biological_target_id
                  AND relation.crop_id = :crop_id
                  AND profile.technology_stack_id =
                      :technology_stack_id
                  AND profile.status = 'PUBLISHED'
                  AND (
                      relation.jurisdiction_code IS NULL
                      OR relation.jurisdiction_code =
                         :jurisdiction_code
                  )
                  AND profile.valid_from <= CURRENT_TIMESTAMP
                  AND (
                      profile.valid_until IS NULL
                      OR profile.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY profile.valid_from DESC
                LIMIT 1
                """
            ),
            {
                "biological_target_id": context.biological_target_id,
                "crop_id": context.crop_id,
                "technology_stack_id": context.technology_stack_id,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().one_or_none()
    return dict(row) if row else None


async def load_action_threshold_state(
    session: AsyncSession,
    *,
    context: AssessmentInput,
) -> dict[str, Any] | None:
    if context.scouting_observation_id is None:
        return None

    row = (
        await session.execute(
            text(
                """
                SELECT
                    threshold.id AS threshold_rule_id,
                    threshold.operator,
                    threshold.threshold_value,
                    threshold.threshold_value_upper,
                    threshold.minimum_samples,
                    threshold.action_level_i18n,
                    threshold.rationale_i18n,
                    threshold.source_document_id,
                    measurement.numeric_value,
                    measurement.integer_value,
                    measurement.boolean_value,
                    measurement.ordinal_value,
                    measurement.sample_count
                FROM agronomy.target_crop_relations AS relation
                JOIN agronomy.threshold_rules AS threshold
                  ON threshold.target_crop_relation_id = relation.id
                JOIN tenant.scouting_observations AS observation
                  ON observation.organization_id = :organization_id
                 AND observation.id = :observation_id
                LEFT JOIN tenant.observation_measurements AS measurement
                  ON measurement.organization_id =
                     observation.organization_id
                 AND measurement.observation_id = observation.id
                 AND measurement.monitoring_metric_id =
                     threshold.monitoring_metric_id
                WHERE relation.biological_target_id =
                      :biological_target_id
                  AND relation.crop_id = :crop_id
                  AND threshold.status = 'PUBLISHED'
                  AND (
                      threshold.cultivar_id IS NULL
                      OR threshold.cultivar_id = :cultivar_id
                  )
                  AND (
                      threshold.technology_stack_id IS NULL
                      OR threshold.technology_stack_id =
                         :technology_stack_id
                  )
                  AND (
                      threshold.jurisdiction_code IS NULL
                      OR threshold.jurisdiction_code =
                         :jurisdiction_code
                  )
                  AND (
                      threshold.valid_from IS NULL
                      OR threshold.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      threshold.valid_until IS NULL
                      OR threshold.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY
                    (threshold.technology_stack_id IS NOT NULL) DESC,
                    (threshold.cultivar_id IS NOT NULL) DESC,
                    threshold.valid_from DESC NULLS LAST
                LIMIT 1
                """
            ),
            {
                "organization_id": context.organization_id,
                "observation_id": context.scouting_observation_id,
                "biological_target_id": context.biological_target_id,
                "crop_id": context.crop_id,
                "cultivar_id": context.cultivar_id,
                "technology_stack_id": context.technology_stack_id,
                "jurisdiction_code": context.jurisdiction_code,
            },
        )
    ).mappings().one_or_none()
    return dict(row) if row else None


def find_matching_mixture_rule(
    candidate: Candidate,
    rules: list[dict[str, Any]],
) -> dict[str, Any] | None:
    if candidate.candidate_type != CandidateType.MIXTURE:
        return None

    candidate_keys = {
        (
            component.component_type,
            component.active_ingredient_id,
            component.biological_agent_id,
            component.external_component_code,
        )
        for component in candidate.components
    }

    for rule in rules:
        required = {
            (
                component["component_type"],
                component["active_ingredient_id"],
                component["biological_agent_id"],
                component["external_component_code"],
            )
            for component in rule["components"]
            if component["component_role"]
            in {"REQUIRED", "TRIGGER", "PROHIBITED_WITH"}
        }
        if required and required.issubset(candidate_keys):
            return rule

    return None


def utc_now() -> datetime:
    return datetime.now().astimezone()
