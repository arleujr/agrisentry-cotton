from __future__ import annotations

from app.decision.models import (
    AssessmentInput,
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def input_completeness(context: AssessmentInput) -> CheckResult:
    missing: list[str] = []
    if context.crop_id is None:
        missing.append("crop_id")
    if context.biological_target_id is None:
        missing.append("biological_target_id")
    if context.cultivar_id is None:
        missing.append("cultivar_id")

    if missing:
        return CheckResult(
            check_code="INPUT_COMPLETENESS",
            status=CheckStatus.FAILED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.PROHIBIT,
            is_blocking=True,
            message_i18n=bilingual(
                "Dados essenciais do ciclo estão ausentes.",
                "Essential crop-cycle data is missing.",
            ),
            details={"missing_fields": missing},
        )

    return CheckResult(
        check_code="INPUT_COMPLETENESS",
        status=CheckStatus.PASSED,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW,
        is_blocking=False,
        message_i18n=bilingual(
            "Os dados essenciais estão presentes.",
            "Essential data is present.",
        ),
    )


def crop_cycle_state(context: AssessmentInput) -> CheckResult:
    allowed = context.cycle_status in {"PLANNED", "ACTIVE"}
    return CheckResult(
        check_code="CROP_CYCLE_STATE",
        status=CheckStatus.PASSED if allowed else CheckStatus.FAILED,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW if allowed else RuleEffect.PROHIBIT,
        is_blocking=not allowed,
        message_i18n=bilingual(
            (
                "O ciclo agrícola permite avaliação."
                if allowed
                else "O ciclo agrícola não permite novas avaliações."
            ),
            (
                "The crop cycle allows assessment."
                if allowed
                else "The crop cycle does not allow new assessments."
            ),
        ),
        details={"cycle_status": context.cycle_status},
    )


def cultivar_verification(context: AssessmentInput) -> CheckResult:
    if context.cultivar_id is None:
        return CheckResult(
            check_code="CULTIVAR_VERIFICATION",
            status=CheckStatus.FAILED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.PROHIBIT,
            is_blocking=True,
            message_i18n=bilingual(
                "A cultivar não foi informada.",
                "The cultivar was not provided.",
            ),
        )

    if context.cultivar_verification == "VERIFIED":
        return CheckResult(
            check_code="CULTIVAR_VERIFICATION",
            status=CheckStatus.PASSED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.ALLOW,
            is_blocking=False,
            message_i18n=bilingual(
                "A cultivar foi verificada.",
                "The cultivar was verified.",
            ),
        )

    return CheckResult(
        check_code="CULTIVAR_VERIFICATION",
        status=CheckStatus.UNKNOWN,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.UNKNOWN,
        is_blocking=True,
        message_i18n=bilingual(
            "A cultivar ainda não possui verificação suficiente.",
            "The cultivar does not yet have sufficient verification.",
        ),
        details={"verification_status": context.cultivar_verification},
    )


def technology_stack_verification(context: AssessmentInput) -> CheckResult:
    if context.technology_stack_id is None:
        return CheckResult(
            check_code="TECHNOLOGY_STACK_VERIFICATION",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "Nenhum pacote biotecnológico foi informado.",
                "No biotechnology stack was provided.",
            ),
        )

    if context.stack_verification == "VERIFIED":
        return CheckResult(
            check_code="TECHNOLOGY_STACK_VERIFICATION",
            status=CheckStatus.PASSED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.ALLOW,
            is_blocking=False,
            message_i18n=bilingual(
                "O pacote biotecnológico foi verificado.",
                "The biotechnology stack was verified.",
            ),
        )

    return CheckResult(
        check_code="TECHNOLOGY_STACK_VERIFICATION",
        status=CheckStatus.UNKNOWN,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.UNKNOWN,
        is_blocking=True,
        message_i18n=bilingual(
            "O pacote biotecnológico ainda não foi verificado.",
            "The biotechnology stack has not yet been verified.",
        ),
        details={"verification_status": context.stack_verification},
    )


def weather_window(context: AssessmentInput) -> CheckResult:
    weather = context.request_payload.get("weather_snapshot")
    if not weather:
        return CheckResult(
            check_code="WEATHER_WINDOW",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "Não há dados climáticos suficientes para auditar a aplicação.",
                "There is not enough weather data to audit the application.",
            ),
            details={"reason": "weather_snapshot_missing"},
        )

    return CheckResult(
        check_code="WEATHER_WINDOW",
        status=CheckStatus.WARNING,
        severity=CheckSeverity.CONDITIONAL,
        rule_effect=RuleEffect.ALLOW_WITH_CONDITIONS,
        is_blocking=False,
        message_i18n=bilingual(
            "Os dados climáticos foram recebidos, mas ainda exigem uma regra publicada.",
            "Weather data was received, but a published rule is still required.",
        ),
        details={
            "policy": "No agronomic threshold is hard-coded in the application",
            "weather_snapshot": weather,
        },
    )
