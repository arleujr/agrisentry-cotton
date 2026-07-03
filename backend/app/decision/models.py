from __future__ import annotations

from dataclasses import dataclass, field
from datetime import datetime
from enum import StrEnum
from typing import Any
from uuid import UUID


class AssessmentDecision(StrEnum):
    ELIGIBLE = "ELIGIBLE"
    ELIGIBLE_WITH_CONDITIONS = "ELIGIBLE_WITH_CONDITIONS"
    WARNING = "WARNING"
    BLOCKED = "BLOCKED"
    INSUFFICIENT_DATA = "INSUFFICIENT_DATA"


class CheckStatus(StrEnum):
    PASSED = "PASSED"
    FAILED = "FAILED"
    WARNING = "WARNING"
    NOT_APPLICABLE = "NOT_APPLICABLE"
    UNKNOWN = "UNKNOWN"


class CheckSeverity(StrEnum):
    HARD_BLOCK = "HARD_BLOCK"
    CONDITIONAL = "CONDITIONAL"
    WARNING = "WARNING"
    INFO = "INFO"


class RuleEffect(StrEnum):
    ALLOW = "ALLOW"
    ALLOW_WITH_CONDITIONS = "ALLOW_WITH_CONDITIONS"
    RESTRICT = "RESTRICT"
    PROHIBIT = "PROHIBIT"
    UNKNOWN = "UNKNOWN"


class CandidateType(StrEnum):
    ACTIVE_INGREDIENT = "ACTIVE_INGREDIENT"
    BIOLOGICAL_AGENT = "BIOLOGICAL_AGENT"
    CONTROL_ACTION = "CONTROL_ACTION"
    MIXTURE = "MIXTURE"


@dataclass(frozen=True, slots=True)
class AssessmentInput:
    organization_id: UUID
    assessment_id: UUID
    job_id: UUID
    created_by: UUID
    crop_cycle_id: UUID
    field_id: UUID
    crop_id: UUID
    cultivar_id: UUID | None
    technology_stack_id: UUID | None
    biological_target_id: UUID
    scouting_observation_id: UUID | None
    requested_application_mode: str | None
    planned_at: datetime | None
    request_payload: dict[str, Any]
    status: str
    cycle_status: str
    cultivar_verification: str
    stack_verification: str
    jurisdiction_code: str | None
    dae: int | None
    timezone: str


@dataclass(frozen=True, slots=True)
class CandidateComponent:
    component_type: str
    active_ingredient_id: UUID | None = None
    biological_agent_id: UUID | None = None
    external_component_code: str | None = None


@dataclass(slots=True)
class Candidate:
    id: UUID
    sequence_no: int
    candidate_type: CandidateType
    application_mode: str | None
    active_ingredient_id: UUID | None = None
    biological_agent_id: UUID | None = None
    control_action_id: UUID | None = None
    source_use_pattern_id: UUID | None = None
    source_control_rule_id: UUID | None = None
    source_label_version_id: UUID | None = None
    source_document_id: UUID | None = None
    source_metadata: dict[str, Any] = field(default_factory=dict)
    components: list[CandidateComponent] = field(default_factory=list)


@dataclass(frozen=True, slots=True)
class CheckResult:
    check_code: str
    status: CheckStatus
    severity: CheckSeverity
    rule_effect: RuleEffect | None
    is_blocking: bool
    message_i18n: dict[str, str]
    details: dict[str, Any] = field(default_factory=dict)
    candidate_id: UUID | None = None


def aggregate_candidate_decision(
    checks: list[CheckResult],
) -> AssessmentDecision:
    if not checks:
        return AssessmentDecision.INSUFFICIENT_DATA

    if any(
        check.status == CheckStatus.FAILED
        and check.severity == CheckSeverity.HARD_BLOCK
        and check.is_blocking
        for check in checks
    ):
        return AssessmentDecision.BLOCKED

    if any(check.status == CheckStatus.UNKNOWN for check in checks):
        return AssessmentDecision.INSUFFICIENT_DATA

    if any(
        check.severity == CheckSeverity.CONDITIONAL
        and check.status in {CheckStatus.WARNING, CheckStatus.FAILED}
        for check in checks
    ):
        return AssessmentDecision.ELIGIBLE_WITH_CONDITIONS

    if any(
        check.severity == CheckSeverity.WARNING
        and check.status in {CheckStatus.WARNING, CheckStatus.FAILED}
        for check in checks
    ):
        return AssessmentDecision.WARNING

    return AssessmentDecision.ELIGIBLE


def aggregate_assessment_decision(
    global_checks: list[CheckResult],
    candidate_decisions: list[AssessmentDecision],
) -> AssessmentDecision:
    if any(
        check.status == CheckStatus.FAILED
        and check.severity == CheckSeverity.HARD_BLOCK
        and check.is_blocking
        for check in global_checks
    ):
        return AssessmentDecision.BLOCKED

    if any(check.status == CheckStatus.UNKNOWN for check in global_checks):
        return AssessmentDecision.INSUFFICIENT_DATA

    if not candidate_decisions:
        return AssessmentDecision.INSUFFICIENT_DATA

    precedence = (
        AssessmentDecision.ELIGIBLE,
        AssessmentDecision.ELIGIBLE_WITH_CONDITIONS,
        AssessmentDecision.WARNING,
        AssessmentDecision.INSUFFICIENT_DATA,
        AssessmentDecision.BLOCKED,
    )
    for decision in precedence:
        if decision in candidate_decisions:
            return decision

    return AssessmentDecision.INSUFFICIENT_DATA
