from __future__ import annotations

from decimal import Decimal
from typing import Any

from app.decision.models import (
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def _observed_value(state: dict[str, Any]) -> Any:
    for field in (
        "numeric_value",
        "integer_value",
        "boolean_value",
        "ordinal_value",
    ):
        if state.get(field) is not None:
            return state[field]
    return None


def _compare(
    operator: str,
    observed: Any,
    lower: Any,
    upper: Any,
) -> bool:
    if operator == "PRESENCE":
        return bool(observed)

    if observed is None:
        return False

    observed_decimal = Decimal(str(observed))
    lower_decimal = Decimal(str(lower)) if lower is not None else None
    upper_decimal = Decimal(str(upper)) if upper is not None else None

    if operator == "GT":
        return lower_decimal is not None and observed_decimal > lower_decimal
    if operator == "GTE":
        return lower_decimal is not None and observed_decimal >= lower_decimal
    if operator == "LT":
        return lower_decimal is not None and observed_decimal < lower_decimal
    if operator == "LTE":
        return lower_decimal is not None and observed_decimal <= lower_decimal
    if operator == "EQ":
        return lower_decimal is not None and observed_decimal == lower_decimal
    if operator == "BETWEEN":
        return (
            lower_decimal is not None
            and upper_decimal is not None
            and lower_decimal <= observed_decimal <= upper_decimal
        )
    return False


def action_threshold(
    state: dict[str, Any] | None,
) -> CheckResult:
    if state is None:
        return CheckResult(
            check_code="ACTION_THRESHOLD",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=False,
            message_i18n=bilingual(
                "Não há observação e regra suficientes para calcular o nível de ação.",
                "There is not enough observation and rule data to calculate the action threshold.",
            ),
        )

    observed = _observed_value(state)
    minimum_samples = state.get("minimum_samples")
    sample_count = state.get("sample_count")

    if observed is None:
        return CheckResult(
            check_code="ACTION_THRESHOLD",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=False,
            message_i18n=bilingual(
                "A métrica exigida pelo nível de ação não foi medida.",
                "The metric required by the action threshold was not measured.",
            ),
            details=state,
        )

    if (
        minimum_samples is not None
        and (sample_count is None or sample_count < minimum_samples)
    ):
        return CheckResult(
            check_code="ACTION_THRESHOLD",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=False,
            message_i18n=bilingual(
                "O número mínimo de amostras não foi atingido.",
                "The minimum number of samples was not reached.",
            ),
            details=state,
        )

    reached = _compare(
        str(state["operator"]),
        observed,
        state.get("threshold_value"),
        state.get("threshold_value_upper"),
    )

    return CheckResult(
        check_code="ACTION_THRESHOLD",
        status=CheckStatus.PASSED if reached else CheckStatus.WARNING,
        severity=CheckSeverity.CONDITIONAL,
        rule_effect=(
            RuleEffect.ALLOW_WITH_CONDITIONS
            if reached
            else RuleEffect.RESTRICT
        ),
        is_blocking=False,
        message_i18n=bilingual(
            (
                "O nível de ação foi atingido."
                if reached
                else (
                    "O nível de ação não foi atingido; priorize "
                    "monitoramento e alternativas integradas."
                )
            ),
            (
                "The action threshold was reached."
                if reached
                else (
                    "The action threshold was not reached; prioritize "
                    "monitoring and integrated alternatives."
                )
            ),
        ),
        details={
            **state,
            "observed_value": observed,
            "threshold_reached": reached,
        },
    )
