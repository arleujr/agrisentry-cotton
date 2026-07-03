from __future__ import annotations

from typing import Any

from app.decision.models import (
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def carryover_check(
    conflicts: list[dict[str, Any]],
) -> CheckResult:
    if not conflicts:
        return CheckResult(
            check_code="CARRYOVER",
            status=CheckStatus.PASSED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.ALLOW,
            is_blocking=False,
            message_i18n=bilingual(
                "Nenhum conflito residual publicado foi identificado.",
                "No published residual conflict was identified.",
            ),
        )

    return CheckResult(
        check_code="CARRYOVER",
        status=CheckStatus.FAILED,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.PROHIBIT,
        is_blocking=True,
        message_i18n=bilingual(
            "Foi identificado intervalo residual não cumprido no histórico do talhão.",
            "An unmet residual interval was identified in the field history.",
        ),
        details={
            "conflict_count": len(conflicts),
            "conflicts": conflicts,
        },
    )
