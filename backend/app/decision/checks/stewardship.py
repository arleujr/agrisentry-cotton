from __future__ import annotations

from typing import Any

from app.decision.models import (
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def stewardship_checks(
    state: dict[str, Any],
) -> list[CheckResult]:
    required = int(state.get("required_programs") or 0)
    if required == 0:
        not_applicable = CheckResult(
            check_code="STEWARDSHIP_PROGRAM",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "Nenhum programa obrigatório foi associado ao stack.",
                "No mandatory program was associated with the stack.",
            ),
        )
        return [
            not_applicable,
            CheckResult(
                check_code="REFUGE_AREA",
                status=CheckStatus.NOT_APPLICABLE,
                severity=CheckSeverity.INFO,
                rule_effect=None,
                is_blocking=False,
                message_i18n=not_applicable.message_i18n,
            ),
            CheckResult(
                check_code="REFUGE_DISTANCE",
                status=CheckStatus.NOT_APPLICABLE,
                severity=CheckSeverity.INFO,
                rule_effect=None,
                is_blocking=False,
                message_i18n=not_applicable.message_i18n,
            ),
            CheckResult(
                check_code="REFUGE_CONFIGURATION",
                status=CheckStatus.NOT_APPLICABLE,
                severity=CheckSeverity.INFO,
                rule_effect=None,
                is_blocking=False,
                message_i18n=not_applicable.message_i18n,
            ),
        ]

    plan_status = state.get("plan_status")
    program_ok = plan_status == "COMPLIANT"
    program = CheckResult(
        check_code="STEWARDSHIP_PROGRAM",
        status=CheckStatus.PASSED if program_ok else CheckStatus.FAILED,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW if program_ok else RuleEffect.PROHIBIT,
        is_blocking=not program_ok,
        message_i18n=bilingual(
            (
                "O plano obrigatório de stewardship está conforme."
                if program_ok
                else "O plano obrigatório de stewardship não está conforme."
            ),
            (
                "The mandatory stewardship plan is compliant."
                if program_ok
                else "The mandatory stewardship plan is not compliant."
            ),
        ),
        details={
            "required_programs": required,
            "plan_status": plan_status,
        },
    )

    rules = state.get("rules", [])
    area_rules = [
        item
        for item in rules
        if str(item.get("rule_type")) == "REFUGE_MINIMUM_AREA"
    ]
    distance_rules = [
        item
        for item in rules
        if str(item.get("rule_type")) == "REFUGE_MAXIMUM_DISTANCE"
    ]
    configuration_rules = [
        item
        for item in rules
        if str(item.get("rule_type")) == "REFUGE_CONFIGURATION"
    ]

    percentage = state.get("refuge_percentage")
    if not area_rules:
        area = CheckResult(
            check_code="REFUGE_AREA",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "O programa não possui regra publicada de área de refúgio.",
                "The program has no published refuge-area rule.",
            ),
        )
    elif percentage is None:
        area = CheckResult(
            check_code="REFUGE_AREA",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "A métrica espacial da área de refúgio não foi calculada.",
                "The spatial refuge-area metric was not calculated.",
            ),
        )
    else:
        minimum = max(
            float(rule["minimum_percentage"])
            for rule in area_rules
            if rule.get("minimum_percentage") is not None
        )
        passed = float(percentage) >= minimum
        area = CheckResult(
            check_code="REFUGE_AREA",
            status=CheckStatus.PASSED if passed else CheckStatus.FAILED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.ALLOW if passed else RuleEffect.PROHIBIT,
            is_blocking=not passed,
            message_i18n=bilingual(
                (
                    "A área de refúgio atende à regra publicada."
                    if passed
                    else "A área de refúgio está abaixo da regra publicada."
                ),
                (
                    "The refuge area meets the published rule."
                    if passed
                    else "The refuge area is below the published rule."
                ),
            ),
            details={
                "measured_percentage": percentage,
                "minimum_percentage": minimum,
            },
        )

    distance = state.get("minimum_distance_m")
    if not distance_rules:
        distance_check = CheckResult(
            check_code="REFUGE_DISTANCE",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "O programa não possui regra publicada de distância.",
                "The program has no published distance rule.",
            ),
        )
    elif distance is None:
        distance_check = CheckResult(
            check_code="REFUGE_DISTANCE",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "A distância do refúgio não foi calculada.",
                "The refuge distance was not calculated.",
            ),
        )
    else:
        maximum = min(
            float(rule["maximum_distance_meters"])
            for rule in distance_rules
            if rule.get("maximum_distance_meters") is not None
        )
        passed = float(distance) <= maximum
        distance_check = CheckResult(
            check_code="REFUGE_DISTANCE",
            status=CheckStatus.PASSED if passed else CheckStatus.FAILED,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.ALLOW if passed else RuleEffect.PROHIBIT,
            is_blocking=not passed,
            message_i18n=bilingual(
                (
                    "A distância do refúgio atende à regra publicada."
                    if passed
                    else "A distância do refúgio excede a regra publicada."
                ),
                (
                    "The refuge distance meets the published rule."
                    if passed
                    else "The refuge distance exceeds the published rule."
                ),
            ),
            details={
                "measured_distance_m": distance,
                "maximum_distance_m": maximum,
            },
        )

    if not configuration_rules:
        configuration = CheckResult(
            check_code="REFUGE_CONFIGURATION",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "A configuração do refúgio ainda exige validação por regra publicada.",
                "The refuge configuration still requires validation by a published rule.",
            ),
        )
    else:
        configuration = CheckResult(
            check_code="REFUGE_CONFIGURATION",
            status=CheckStatus.WARNING,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.ALLOW_WITH_CONDITIONS,
            is_blocking=False,
            message_i18n=bilingual(
                "A regra de configuração existe; a validação geométrica detalhada será expandida.",
                "A configuration rule exists; detailed geometric validation will be expanded.",
            ),
            details={"rule_count": len(configuration_rules)},
        )

    return [program, area, distance_check, configuration]
