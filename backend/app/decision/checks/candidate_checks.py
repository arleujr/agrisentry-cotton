from __future__ import annotations

from typing import Any

from app.decision.models import (
    AssessmentInput,
    Candidate,
    CandidateType,
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.services.i18n import bilingual


def target_effectiveness(candidate: Candidate) -> CheckResult:
    has_evidence = (
        candidate.source_use_pattern_id is not None
        or candidate.source_control_rule_id is not None
        or (
            candidate.candidate_type == CandidateType.MIXTURE
            and bool(candidate.source_metadata.get("all_components_registered"))
        )
    )
    return CheckResult(
        check_code="TARGET_EFFECTIVENESS",
        status=CheckStatus.PASSED if has_evidence else CheckStatus.UNKNOWN,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW if has_evidence else RuleEffect.UNKNOWN,
        is_blocking=not has_evidence,
        message_i18n=bilingual(
            (
                "Existe evidência catalogada para o alvo."
                if has_evidence
                else "Não foi encontrada evidência publicada de eficácia para o alvo."
            ),
            (
                "Cataloged evidence exists for the target."
                if has_evidence
                else "No published efficacy evidence was found for the target."
            ),
        ),
        candidate_id=candidate.id,
    )


def product_registration(candidate: Candidate) -> CheckResult:
    if candidate.candidate_type == CandidateType.CONTROL_ACTION:
        return CheckResult(
            check_code="PRODUCT_REGISTRATION",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "A alternativa não química não depende de registro de produto.",
                "The non-chemical alternative does not depend on product registration.",
            ),
            candidate_id=candidate.id,
        )

    if candidate.candidate_type == CandidateType.MIXTURE:
        registered = all(
            (component.active_ingredient_id is None
            and component.biological_agent_id is None)
            or candidate.source_metadata.get("all_components_registered", False)
            for component in candidate.components
        )
    else:
        registered = candidate.source_use_pattern_id is not None

    return CheckResult(
        check_code="PRODUCT_REGISTRATION",
        status=CheckStatus.PASSED if registered else CheckStatus.UNKNOWN,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW if registered else RuleEffect.UNKNOWN,
        is_blocking=not registered,
        message_i18n=bilingual(
            (
                "O candidato possui padrão de uso regulatório rastreável."
                if registered
                else "O registro regulatório do candidato não foi comprovado."
            ),
            (
                "The candidate has a traceable regulatory use pattern."
                if registered
                else "The candidate regulatory registration was not proven."
            ),
        ),
        candidate_id=candidate.id,
    )


def label_use_pattern(candidate: Candidate) -> CheckResult:
    if candidate.candidate_type == CandidateType.CONTROL_ACTION:
        return CheckResult(
            check_code="LABEL_USE_PATTERN",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "A alternativa não química segue sua regra técnica catalogada.",
                "The non-chemical alternative follows its cataloged technical rule.",
            ),
            candidate_id=candidate.id,
        )

    valid = (
        candidate.source_use_pattern_id is not None
        or (
            candidate.candidate_type == CandidateType.MIXTURE
            and bool(candidate.source_metadata.get("all_components_registered"))
        )
    )
    return CheckResult(
        check_code="LABEL_USE_PATTERN",
        status=CheckStatus.PASSED if valid else CheckStatus.UNKNOWN,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW if valid else RuleEffect.UNKNOWN,
        is_blocking=not valid,
        message_i18n=bilingual(
            (
                "O padrão de uso está vinculado a uma bula versionada."
                if valid
                else "Não foi encontrado padrão de uso publicado."
            ),
            (
                "The use pattern is linked to a versioned label."
                if valid
                else "No published use pattern was found."
            ),
        ),
        candidate_id=candidate.id,
    )


def phenology_window(
    context: AssessmentInput,
    candidate: Candidate,
) -> CheckResult:
    if candidate.candidate_type == CandidateType.CONTROL_ACTION:
        return CheckResult(
            check_code="PHENOLOGY_WINDOW",
            status=CheckStatus.PASSED,
            severity=CheckSeverity.CONDITIONAL,
            rule_effect=RuleEffect.ALLOW,
            is_blocking=False,
            message_i18n=bilingual(
                "A alternativa integrada será refinada pelas regras de estágio.",
                "The integrated alternative will be refined by stage rules.",
            ),
            candidate_id=candidate.id,
        )

    dae_start = candidate.source_metadata.get("dae_start")
    dae_end = candidate.source_metadata.get("dae_end")

    if dae_start is None and dae_end is None:
        return CheckResult(
            check_code="PHENOLOGY_WINDOW",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "A janela fenológica não pôde ser determinada por DAE.",
                "The phenology window could not be determined by DAE.",
            ),
            details={"stage_based_rule": True},
            candidate_id=candidate.id,
        )

    if context.dae is None:
        return CheckResult(
            check_code="PHENOLOGY_WINDOW",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "Não foi possível calcular os dias após a emergência.",
                "Days after emergence could not be calculated.",
            ),
            candidate_id=candidate.id,
        )

    inside = (
        (dae_start is None or context.dae >= int(dae_start))
        and (dae_end is None or context.dae <= int(dae_end))
    )
    return CheckResult(
        check_code="PHENOLOGY_WINDOW",
        status=CheckStatus.PASSED if inside else CheckStatus.FAILED,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.ALLOW if inside else RuleEffect.PROHIBIT,
        is_blocking=not inside,
        message_i18n=bilingual(
            (
                "O DAE está dentro da janela catalogada."
                if inside
                else "O DAE está fora da janela catalogada."
            ),
            (
                "DAE is within the cataloged window."
                if inside
                else "DAE is outside the cataloged window."
            ),
        ),
        details={
            "dae": context.dae,
            "dae_start": dae_start,
            "dae_end": dae_end,
        },
        candidate_id=candidate.id,
    )


def trait_compatibility(
    candidate: Candidate,
    compatibility: dict[str, Any] | None,
) -> CheckResult:
    if candidate.candidate_type not in {
        CandidateType.ACTIVE_INGREDIENT,
        CandidateType.MIXTURE,
    }:
        return CheckResult(
            check_code="TRAIT_COMPATIBILITY",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "O check genético não se aplica a esta alternativa.",
                "The genetic check does not apply to this alternative.",
            ),
            candidate_id=candidate.id,
        )

    if compatibility is None:
        return CheckResult(
            check_code="TRAIT_COMPATIBILITY",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "Não há evidência genética suficiente para liberar o candidato.",
                "There is insufficient genetic evidence to release the candidate.",
            ),
            candidate_id=candidate.id,
        )

    status = str(compatibility.get("compatibility_status", "UNKNOWN"))
    if status == "COMPATIBLE":
        check_status = CheckStatus.PASSED
        effect = RuleEffect.ALLOW
        blocking = False
    elif status == "PARTIALLY_COMPATIBLE":
        check_status = CheckStatus.WARNING
        effect = RuleEffect.ALLOW_WITH_CONDITIONS
        blocking = False
    elif status == "NOT_COMPATIBLE":
        check_status = CheckStatus.FAILED
        effect = RuleEffect.PROHIBIT
        blocking = True
    else:
        check_status = CheckStatus.UNKNOWN
        effect = RuleEffect.UNKNOWN
        blocking = True

    return CheckResult(
        check_code="TRAIT_COMPATIBILITY",
        status=check_status,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=effect,
        is_blocking=blocking,
        message_i18n=bilingual(
            f"Compatibilidade genética: {status}.",
            f"Genetic compatibility: {status}.",
        ),
        details=compatibility,
        candidate_id=candidate.id,
    )


def stack_application_rule(
    context: AssessmentInput,
    candidate: Candidate,
    rule: dict[str, Any] | None,
) -> list[CheckResult]:
    if context.technology_stack_id is None or candidate.active_ingredient_id is None:
        message = bilingual(
            "Não há regra de stack aplicável ao candidato.",
            "No stack rule applies to the candidate.",
        )
        return [
            CheckResult(
                check_code="STACK_APPLICATION_MODE",
                status=CheckStatus.NOT_APPLICABLE,
                severity=CheckSeverity.INFO,
                rule_effect=None,
                is_blocking=False,
                message_i18n=message,
                candidate_id=candidate.id,
            ),
            CheckResult(
                check_code="STACK_CUTOFF",
                status=CheckStatus.NOT_APPLICABLE,
                severity=CheckSeverity.INFO,
                rule_effect=None,
                is_blocking=False,
                message_i18n=message,
                candidate_id=candidate.id,
            ),
        ]

    if rule is None:
        unknown = bilingual(
            "Não existe regra operacional publicada para o stack e ingrediente.",
            "No published operational rule exists for the stack and ingredient.",
        )
        return [
            CheckResult(
                check_code="STACK_APPLICATION_MODE",
                status=CheckStatus.UNKNOWN,
                severity=CheckSeverity.HARD_BLOCK,
                rule_effect=RuleEffect.UNKNOWN,
                is_blocking=True,
                message_i18n=unknown,
                candidate_id=candidate.id,
            ),
            CheckResult(
                check_code="STACK_CUTOFF",
                status=CheckStatus.UNKNOWN,
                severity=CheckSeverity.HARD_BLOCK,
                rule_effect=RuleEffect.UNKNOWN,
                is_blocking=True,
                message_i18n=unknown,
                candidate_id=candidate.id,
            ),
        ]

    rule_effect = RuleEffect(str(rule["rule_effect"]))
    mode_allowed = (
        candidate.application_mode is None
        or candidate.application_mode == str(rule["application_mode"])
    )
    mode_blocked = not mode_allowed or rule_effect == RuleEffect.PROHIBIT

    mode_check = CheckResult(
        check_code="STACK_APPLICATION_MODE",
        status=CheckStatus.FAILED if mode_blocked else CheckStatus.PASSED,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=RuleEffect.PROHIBIT if mode_blocked else rule_effect,
        is_blocking=mode_blocked,
        message_i18n=bilingual(
            (
                "A modalidade é compatível com a regra do stack."
                if not mode_blocked
                else "A modalidade viola a regra do stack."
            ),
            (
                "The application mode matches the stack rule."
                if not mode_blocked
                else "The application mode violates the stack rule."
            ),
        ),
        details=rule,
        candidate_id=candidate.id,
    )

    dae_start = rule.get("dae_start")
    dae_end = rule.get("dae_end")
    if context.dae is None:
        cutoff_status = CheckStatus.UNKNOWN
        cutoff_effect = RuleEffect.UNKNOWN
        cutoff_blocking = True
    else:
        cutoff_ok = (
            (dae_start is None or context.dae >= int(dae_start))
            and (dae_end is None or context.dae <= int(dae_end))
        )
        cutoff_status = CheckStatus.PASSED if cutoff_ok else CheckStatus.FAILED
        cutoff_effect = rule_effect if cutoff_ok else RuleEffect.PROHIBIT
        cutoff_blocking = not cutoff_ok

    cutoff_check = CheckResult(
        check_code="STACK_CUTOFF",
        status=cutoff_status,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=cutoff_effect,
        is_blocking=cutoff_blocking,
        message_i18n=bilingual(
            (
                "O candidato está dentro do cut-off do stack."
                if cutoff_status == CheckStatus.PASSED
                else "O cut-off do stack não foi atendido."
            ),
            (
                "The candidate is within the stack cut-off."
                if cutoff_status == CheckStatus.PASSED
                else "The stack cut-off was not met."
            ),
        ),
        details={
            "dae": context.dae,
            "dae_start": dae_start,
            "dae_end": dae_end,
            "requires_shield": rule.get("requires_shield"),
            "requires_directed_spray": rule.get("requires_directed_spray"),
        },
        candidate_id=candidate.id,
    )
    return [mode_check, cutoff_check]


def mixture_compatibility(
    candidate: Candidate,
    matched_rule: dict[str, Any] | None,
) -> CheckResult:
    if candidate.candidate_type != CandidateType.MIXTURE:
        return CheckResult(
            check_code="MIXTURE_COMPATIBILITY",
            status=CheckStatus.NOT_APPLICABLE,
            severity=CheckSeverity.INFO,
            rule_effect=None,
            is_blocking=False,
            message_i18n=bilingual(
                "O candidato não é uma mistura.",
                "The candidate is not a mixture.",
            ),
            candidate_id=candidate.id,
        )

    if matched_rule is None:
        return CheckResult(
            check_code="MIXTURE_COMPATIBILITY",
            status=CheckStatus.UNKNOWN,
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=RuleEffect.UNKNOWN,
            is_blocking=True,
            message_i18n=bilingual(
                "Não há regra publicada suficiente para liberar a mistura.",
                "There is no sufficient published rule to release the mixture.",
            ),
            candidate_id=candidate.id,
        )

    effect = str(matched_rule["effect"])
    if effect == "COMPATIBLE":
        status = CheckStatus.PASSED
        rule_effect = RuleEffect.ALLOW
        blocking = False
    elif effect == "CONDITIONAL":
        status = CheckStatus.WARNING
        rule_effect = RuleEffect.ALLOW_WITH_CONDITIONS
        blocking = False
    elif effect == "NOT_RECOMMENDED":
        status = CheckStatus.WARNING
        rule_effect = RuleEffect.RESTRICT
        blocking = False
    elif effect == "PROHIBITED":
        status = CheckStatus.FAILED
        rule_effect = RuleEffect.PROHIBIT
        blocking = True
    else:
        status = CheckStatus.UNKNOWN
        rule_effect = RuleEffect.UNKNOWN
        blocking = True

    return CheckResult(
        check_code="MIXTURE_COMPATIBILITY",
        status=status,
        severity=CheckSeverity.HARD_BLOCK,
        rule_effect=rule_effect,
        is_blocking=blocking,
        message_i18n=bilingual(
            f"Resultado da regra de mistura: {effect}.",
            f"Mixture rule result: {effect}.",
        ),
        details=matched_rule,
        candidate_id=candidate.id,
    )
