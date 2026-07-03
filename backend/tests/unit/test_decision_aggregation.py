from uuid import uuid4

from app.decision.models import (
    AssessmentDecision,
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
    aggregate_assessment_decision,
    aggregate_candidate_decision,
)


def check(
    *,
    status: CheckStatus,
    severity: CheckSeverity,
    blocking: bool = False,
) -> CheckResult:
    return CheckResult(
        check_code="TEST_CHECK",
        status=status,
        severity=severity,
        rule_effect=RuleEffect.UNKNOWN,
        is_blocking=blocking,
        message_i18n={"pt-BR": "Teste", "en": "Test"},
        candidate_id=uuid4(),
    )


def test_hard_block_wins_for_candidate() -> None:
    result = aggregate_candidate_decision(
        [
            check(
                status=CheckStatus.PASSED,
                severity=CheckSeverity.INFO,
            ),
            check(
                status=CheckStatus.FAILED,
                severity=CheckSeverity.HARD_BLOCK,
                blocking=True,
            ),
        ]
    )
    assert result == AssessmentDecision.BLOCKED


def test_unknown_is_fail_closed() -> None:
    result = aggregate_candidate_decision(
        [
            check(
                status=CheckStatus.UNKNOWN,
                severity=CheckSeverity.CONDITIONAL,
            )
        ]
    )
    assert result == AssessmentDecision.INSUFFICIENT_DATA


def test_eligible_alternative_keeps_assessment_eligible() -> None:
    result = aggregate_assessment_decision(
        global_checks=[],
        candidate_decisions=[
            AssessmentDecision.BLOCKED,
            AssessmentDecision.ELIGIBLE,
        ],
    )
    assert result == AssessmentDecision.ELIGIBLE


def test_global_hard_block_blocks_all_candidates() -> None:
    result = aggregate_assessment_decision(
        global_checks=[
            check(
                status=CheckStatus.FAILED,
                severity=CheckSeverity.HARD_BLOCK,
                blocking=True,
            )
        ],
        candidate_decisions=[AssessmentDecision.ELIGIBLE],
    )
    assert result == AssessmentDecision.BLOCKED
