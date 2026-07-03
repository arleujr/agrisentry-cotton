from __future__ import annotations

import json
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.decision.models import (
    AssessmentDecision,
    AssessmentInput,
    Candidate,
    CheckResult,
    aggregate_assessment_decision,
    aggregate_candidate_decision,
)
from app.services.hashing import sha256_json
from app.services.i18n import bilingual


async def persist_input_snapshot(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    stewardship_state: dict[str, Any],
    threshold_state: dict[str, Any] | None,
) -> None:
    crop_cycle_snapshot = {
        "crop_cycle_id": str(context.crop_cycle_id),
        "field_id": str(context.field_id),
        "crop_id": str(context.crop_id),
        "cultivar_id": str(context.cultivar_id) if context.cultivar_id else None,
        "technology_stack_id": (
            str(context.technology_stack_id)
            if context.technology_stack_id
            else None
        ),
        "cycle_status": context.cycle_status,
        "cultivar_verification": context.cultivar_verification,
        "stack_verification": context.stack_verification,
        "dae": context.dae,
        "timezone": context.timezone,
    }
    scouting_snapshot = (
        {
            "scouting_observation_id": str(context.scouting_observation_id),
            "threshold_state": threshold_state,
        }
        if context.scouting_observation_id
        else None
    )
    weather_snapshot = context.request_payload.get("weather_snapshot")
    stewardship_snapshot = stewardship_state
    snapshot_document = {
        "crop_cycle": crop_cycle_snapshot,
        "scouting": scouting_snapshot,
        "weather": weather_snapshot,
        "stewardship": stewardship_snapshot,
    }

    await session.execute(
        text(
            """
            INSERT INTO decision.assessment_input_snapshots (
                organization_id,
                assessment_id,
                snapshot_version,
                crop_cycle_snapshot,
                scouting_snapshot,
                weather_snapshot,
                stewardship_snapshot,
                snapshot_hash_sha256
            )
            VALUES (
                :organization_id,
                :assessment_id,
                1,
                CAST(:crop_cycle_snapshot AS JSONB),
                CAST(:scouting_snapshot AS JSONB),
                CAST(:weather_snapshot AS JSONB),
                CAST(:stewardship_snapshot AS JSONB),
                :snapshot_hash
            )
            """
        ),
        {
            "organization_id": context.organization_id,
            "assessment_id": context.assessment_id,
            "crop_cycle_snapshot": json.dumps(crop_cycle_snapshot, default=str),
            "scouting_snapshot": (
                json.dumps(scouting_snapshot, default=str)
                if scouting_snapshot is not None
                else None
            ),
            "weather_snapshot": (
                json.dumps(weather_snapshot, default=str)
                if weather_snapshot is not None
                else None
            ),
            "stewardship_snapshot": json.dumps(
                stewardship_snapshot,
                default=str,
            ),
            "snapshot_hash": sha256_json(snapshot_document),
        },
    )


async def persist_candidates_and_checks(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    candidates: list[Candidate],
    global_checks: list[CheckResult],
    candidate_checks: dict[UUID, list[CheckResult]],
) -> tuple[
    dict[UUID, AssessmentDecision],
    AssessmentDecision,
]:
    for candidate in candidates:
        await session.execute(
            text(
                """
                INSERT INTO decision.assessment_candidates (
                    organization_id,
                    id,
                    assessment_id,
                    candidate_type,
                    active_ingredient_id,
                    biological_agent_id,
                    control_action_id,
                    application_mode,
                    sequence_no,
                    summary_i18n
                )
                VALUES (
                    :organization_id,
                    :candidate_id,
                    :assessment_id,
                    CAST(:candidate_type AS decision.candidate_type),
                    :active_ingredient_id,
                    :biological_agent_id,
                    :control_action_id,
                    CAST(:application_mode AS catalog.application_mode),
                    :sequence_no,
                    CAST(:summary_i18n AS JSONB)
                )
                """
            ),
            {
                "organization_id": context.organization_id,
                "candidate_id": candidate.id,
                "assessment_id": context.assessment_id,
                "candidate_type": candidate.candidate_type.value,
                "active_ingredient_id": candidate.active_ingredient_id,
                "biological_agent_id": candidate.biological_agent_id,
                "control_action_id": candidate.control_action_id,
                "application_mode": candidate.application_mode,
                "sequence_no": candidate.sequence_no,
                "summary_i18n": json.dumps(
                    bilingual(
                        "Alternativa avaliada pelo Auditor Técnico.",
                        "Alternative evaluated by the Technical Auditor.",
                    ),
                    ensure_ascii=False,
                ),
            },
        )

        for component_index, component in enumerate(
            candidate.components,
            start=1,
        ):
            await session.execute(
                text(
                    """
                    INSERT INTO decision.assessment_candidate_components (
                        organization_id,
                        candidate_id,
                        sequence_no,
                        component_type,
                        active_ingredient_id,
                        biological_agent_id,
                        external_component_code
                    )
                    VALUES (
                        :organization_id,
                        :candidate_id,
                        :sequence_no,
                        CAST(
                            :component_type
                            AS catalog.mixture_component_type
                        ),
                        :active_ingredient_id,
                        :biological_agent_id,
                        :external_component_code
                    )
                    """
                ),
                {
                    "organization_id": context.organization_id,
                    "candidate_id": candidate.id,
                    "sequence_no": component_index,
                    "component_type": component.component_type,
                    "active_ingredient_id": component.active_ingredient_id,
                    "biological_agent_id": component.biological_agent_id,
                    "external_component_code": component.external_component_code,
                },
            )

    global_sequence = 1
    for check in global_checks:
        await _insert_check(
            session,
            context=context,
            check=check,
            sequence_no=global_sequence,
        )
        global_sequence += 1

    for candidate in candidates:
        sequence_no = 1
        for check in candidate_checks.get(candidate.id, []):
            await _insert_check(
                session,
                context=context,
                check=check,
                sequence_no=sequence_no,
            )
            sequence_no += 1

    candidate_decisions = {
        candidate.id: aggregate_candidate_decision(
            global_checks + candidate_checks.get(candidate.id, [])
        )
        for candidate in candidates
    }
    assessment_decision = aggregate_assessment_decision(
        global_checks,
        list(candidate_decisions.values()),
    )
    return candidate_decisions, assessment_decision


async def _insert_check(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    check: CheckResult,
    sequence_no: int,
) -> None:
    await session.execute(
        text(
            """
            INSERT INTO decision.assessment_check_results (
                organization_id,
                id,
                assessment_id,
                candidate_id,
                check_code,
                sequence_no,
                status,
                severity,
                rule_effect,
                is_blocking,
                message_i18n,
                details,
                started_at,
                completed_at
            )
            VALUES (
                :organization_id,
                :check_id,
                :assessment_id,
                :candidate_id,
                :check_code,
                :sequence_no,
                CAST(:status AS decision.check_status),
                CAST(:severity AS decision.check_severity),
                CAST(:rule_effect AS catalog.rule_effect),
                :is_blocking,
                CAST(:message_i18n AS JSONB),
                CAST(:details AS JSONB),
                CURRENT_TIMESTAMP,
                CURRENT_TIMESTAMP
            )
            """
        ),
        {
            "organization_id": context.organization_id,
            "check_id": uuid4(),
            "assessment_id": context.assessment_id,
            "candidate_id": check.candidate_id,
            "check_code": check.check_code,
            "sequence_no": sequence_no,
            "status": check.status.value,
            "severity": check.severity.value,
            "rule_effect": (
                check.rule_effect.value
                if check.rule_effect is not None
                else None
            ),
            "is_blocking": check.is_blocking,
            "message_i18n": json.dumps(
                check.message_i18n,
                ensure_ascii=False,
                default=str,
            ),
            "details": json.dumps(
                check.details,
                ensure_ascii=False,
                default=str,
            ),
        },
    )


async def persist_candidate_evidence(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    candidate: Candidate,
) -> None:
    evidence_rows: list[tuple[str, str, str, UUID, str | None]] = []

    if candidate.source_use_pattern_id:
        evidence_rows.append(
            (
                "REGISTERED_USE_PATTERN",
                "catalog",
                "registered_use_patterns",
                candidate.source_use_pattern_id,
                None,
            )
        )
    if candidate.source_label_version_id:
        evidence_rows.append(
            (
                "LABEL_VERSION",
                "catalog",
                "label_versions",
                candidate.source_label_version_id,
                None,
            )
        )
    if candidate.source_control_rule_id:
        evidence_rows.append(
            (
                "CATALOG_REVISION",
                "agronomy",
                "target_control_rules",
                candidate.source_control_rule_id,
                None,
            )
        )
    if candidate.source_document_id:
        evidence_rows.append(
            (
                "SOURCE_DOCUMENT",
                "integration",
                "source_documents",
                candidate.source_document_id,
                None,
            )
        )

    for evidence_type, schema, table_name, source_id, content_hash in evidence_rows:
        await session.execute(
            text(
                """
                INSERT INTO decision.assessment_evidence (
                    organization_id,
                    id,
                    assessment_id,
                    candidate_id,
                    evidence_type,
                    source_schema,
                    source_table,
                    source_id,
                    content_hash_sha256,
                    excerpt
                )
                VALUES (
                    :organization_id,
                    :evidence_id,
                    :assessment_id,
                    :candidate_id,
                    CAST(:evidence_type AS decision.evidence_type),
                    :source_schema,
                    :source_table,
                    :source_id,
                    :content_hash,
                    CAST(:excerpt AS JSONB)
                )
                """
            ),
            {
                "organization_id": context.organization_id,
                "evidence_id": uuid4(),
                "assessment_id": context.assessment_id,
                "candidate_id": candidate.id,
                "evidence_type": evidence_type,
                "source_schema": schema,
                "source_table": table_name,
                "source_id": source_id,
                "content_hash": content_hash,
                "excerpt": json.dumps(
                    candidate.source_metadata,
                    default=str,
                ),
            },
        )


async def persist_rule_snapshots(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    candidates: list[Candidate],
    stewardship_state: dict[str, Any],
    threshold_state: dict[str, Any] | None,
) -> None:
    snapshots: list[dict[str, Any]] = []

    if threshold_state and threshold_state.get("threshold_rule_id"):
        snapshots.append(
            {
                "schema": "agronomy",
                "table": "threshold_rules",
                "id": threshold_state["threshold_rule_id"],
                "content_hash_sha256": None,
                "snapshot": threshold_state,
            }
        )

    for rule in stewardship_state.get("rules", []):
        if rule.get("id"):
            snapshots.append(
                {
                    "schema": "catalog",
                    "table": "stewardship_rules",
                    "id": rule["id"],
                    "content_hash_sha256": None,
                    "snapshot": rule,
                }
            )

    for candidate in candidates:
        snapshots.extend(
            candidate.source_metadata.get("rule_snapshots", [])
        )

    seen: set[tuple[str, str, UUID]] = set()
    sequence_no = 1
    for item in snapshots:
        source_id = item.get("id")
        if source_id is None:
            continue
        source_uuid = source_id if isinstance(source_id, UUID) else UUID(str(source_id))
        identity = (
            str(item["schema"]),
            str(item["table"]),
            source_uuid,
        )
        if identity in seen:
            continue
        seen.add(identity)

        await session.execute(
            text(
                """
                INSERT INTO decision.assessment_rule_snapshots (
                    organization_id,
                    assessment_id,
                    sequence_no,
                    rule_schema,
                    rule_table,
                    rule_id,
                    content_hash_sha256,
                    snapshot
                )
                VALUES (
                    :organization_id,
                    :assessment_id,
                    :sequence_no,
                    :rule_schema,
                    :rule_table,
                    :rule_id,
                    :content_hash,
                    CAST(:snapshot AS JSONB)
                )
                """
            ),
            {
                "organization_id": context.organization_id,
                "assessment_id": context.assessment_id,
                "sequence_no": sequence_no,
                "rule_schema": item["schema"],
                "rule_table": item["table"],
                "rule_id": source_uuid,
                "content_hash": item.get("content_hash_sha256"),
                "snapshot": json.dumps(
                    item.get("snapshot", {}),
                    default=str,
                    ensure_ascii=False,
                ),
            },
        )
        sequence_no += 1


async def complete_assessment(
    session: AsyncSession,
    *,
    context: AssessmentInput,
    candidates: list[Candidate],
    candidate_decisions: dict[UUID, AssessmentDecision],
    expected_decision: AssessmentDecision,
) -> str:
    result_document = {
        "schema_version": "2.0",
        "assessment_id": str(context.assessment_id),
        "expected_decision": expected_decision.value,
        "candidates": [
            {
                "candidate_id": str(candidate.id),
                "candidate_type": candidate.candidate_type.value,
                "decision": candidate_decisions[candidate.id].value,
                "active_ingredient_id": (
                    str(candidate.active_ingredient_id)
                    if candidate.active_ingredient_id
                    else None
                ),
                "biological_agent_id": (
                    str(candidate.biological_agent_id)
                    if candidate.biological_agent_id
                    else None
                ),
                "control_action_id": (
                    str(candidate.control_action_id)
                    if candidate.control_action_id
                    else None
                ),
                "application_mode": candidate.application_mode,
            }
            for candidate in candidates
        ],
    }

    result = await session.execute(
        text(
            """
            SELECT decision.complete_application_assessment(
                :organization_id,
                :assessment_id,
                CAST(:summary_i18n AS JSONB),
                CAST(:result_document AS JSONB)
            )
            """
        ),
        {
            "organization_id": context.organization_id,
            "assessment_id": context.assessment_id,
            "summary_i18n": json.dumps(
                bilingual(
                    "Avaliação concluída pelo Auditor Técnico.",
                    "Assessment completed by the Technical Auditor.",
                ),
                ensure_ascii=False,
            ),
            "result_document": json.dumps(
                result_document,
                default=str,
            ),
        },
    )
    return str(result.scalar_one())
