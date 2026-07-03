from __future__ import annotations

from datetime import UTC, datetime
from typing import Any

from app.decision.models import (
    Candidate,
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def application_history(
    candidate: Candidate,
    history: dict[str, Any],
    *,
    planned_at: datetime | None,
) -> CheckResult:
    maximum = candidate.source_metadata.get("maximum_applications")
    interval = candidate.source_metadata.get("minimum_interval_days")
    count = int(history.get("application_count") or 0)
    last_applied_at = history.get("last_applied_at")

    violations: list[str] = []
    if maximum is not None and count >= int(maximum):
        violations.append("maximum_applications_reached")

    if interval is not None and last_applied_at is not None:
        target_time = planned_at or datetime.now(UTC)
        elapsed_days = (target_time - last_applied_at).total_seconds() / 86400
        if elapsed_days < int(interval):
            violations.append("minimum_interval_not_reached")
    else:
        elapsed_days = None

    if violations:
        return CheckResult(
            check_code="APPLICATION_HISTORY",
            status=CheckStatus.FAILED,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.RESTRICT,
            is_blocking=False,
            message_i18n=bilingual(
                "O histórico de aplicações exige revisão antes da operação.",
                "Application history requires review before the operation.",
            ),
            details={
                "application_count": count,
                "maximum_applications": maximum,
                "minimum_interval_days": interval,
                "elapsed_days": elapsed_days,
                "violations": violations,
            },
            candidate_id=candidate.id,
        )

    return CheckResult(
        check_code="APPLICATION_HISTORY",
        status=CheckStatus.PASSED,
        severity=CheckSeverity.CONDITIONAL,
        rule_effect=RuleEffect.ALLOW,
        is_blocking=False,
        message_i18n=bilingual(
            "O histórico conhecido não viola os limites catalogados.",
            "The known history does not violate cataloged limits.",
        ),
        details={
            "application_count": count,
            "maximum_applications": maximum,
            "minimum_interval_days": interval,
            "elapsed_days": elapsed_days,
        },
        candidate_id=candidate.id,
    )
