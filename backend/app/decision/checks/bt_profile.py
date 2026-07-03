from __future__ import annotations

from typing import Any

from app.decision.models import (
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def bt_target_profile(
    profile: dict[str, Any] | None,
    *,
    stack_present: bool,
) -> CheckResult:
    if not stack_present:
        return CheckResult(
            check_code="BT_TARGET_PROFILE",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "Não há stack biotecnológico informado.",
                "No biotechnology stack was provided.",
            ),
        )

    if profile is None:
        return CheckResult(
            check_code="BT_TARGET_PROFILE",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=False,
            message_i18n=bilingual(
                "Não foi encontrado perfil publicado de proteção do stack para o alvo.",
                "No published stack-protection profile was found for the target.",
            ),
        )

    level = str(profile.get("protection_level", "UNKNOWN"))
    if level in {"HIGH_EXPECTED_CONTROL", "CONTROL"}:
        status = CheckStatus.WARNING
        effect = RuleEffect.RESTRICT
        message_pt = (
            "O stack possui proteção esperada; mantenha monitoramento e evite aplicação automática."
        )
        message_en = (
            "The stack has expected protection; maintain monitoring "
            "and avoid automatic application."
        )
    elif level in {"SUPPRESSION", "VARIABLE"}:
        status = CheckStatus.WARNING
        effect = RuleEffect.ALLOW_WITH_CONDITIONS
        message_pt = (
            "A proteção do stack é parcial ou variável; "
            "o monitoramento continua obrigatório."
        )
        message_en = "Stack protection is partial or variable; monitoring remains mandatory."
    elif level == "NO_EXPECTED_CONTROL":
        status = CheckStatus.PASSED
        effect = RuleEffect.ALLOW
        message_pt = "O stack não possui controle esperado sobre este alvo."
        message_en = "The stack has no expected control over this target."
    else:
        status = CheckStatus.UNKNOWN
        effect = RuleEffect.UNKNOWN
        message_pt = "O nível de proteção do stack é desconhecido."
        message_en = "The stack protection level is unknown."

    return CheckResult(
        check_code="BT_TARGET_PROFILE",
        status=status,
        severity=CheckSeverity.CONDITIONAL,
        rule_effect=effect,
        is_blocking=False,
        message_i18n=bilingual(message_pt, message_en),
        details=profile,
    )
