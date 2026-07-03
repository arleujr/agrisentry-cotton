from __future__ import annotations

from collections import defaultdict
from typing import Any
from uuid import UUID

from sqlalchemy.ext.asyncio import AsyncSession

from app.decision.checks.bt_profile import bt_target_profile
from app.decision.checks.candidate_checks import (
    label_use_pattern,
    mixture_compatibility,
    phenology_window,
    product_registration,
    stack_application_rule,
    target_effectiveness,
    trait_compatibility,
)
from app.decision.checks.carryover import carryover_check
from app.decision.checks.global_checks import (
    crop_cycle_state,
    cultivar_verification,
    input_completeness,
    technology_stack_verification,
    weather_window,
)
from app.decision.checks.history import application_history
from app.decision.checks.stewardship import stewardship_checks
from app.decision.checks.threshold import action_threshold
from app.decision.models import (
    AssessmentInput,
    Candidate,
    CandidateType,
    CheckResult,
    CheckSeverity,
    CheckStatus,
    RuleEffect,
)
from app.decision.persistence import (
    complete_assessment,
    persist_candidate_evidence,
    persist_candidates_and_checks,
    persist_input_snapshot,
    persist_rule_snapshots,
)
from app.decision.repository import (
    append_requested_candidates,
    discover_catalog_candidates,
    find_matching_mixture_rule,
    load_action_threshold_state,
    load_application_history_state,
    load_assessment_input,
    load_bt_target_profile,
    load_carryover_conflicts,
    load_mixture_rules,
    load_stack_application_rule,
    load_stewardship_state,
    load_trait_compatibility,
    mark_assessment_running,
)
from app.services.i18n import bilingual


class AssessmentEngine:
    async def evaluate(
        self,
        session: AsyncSession,
        *,
        organization_id: UUID,
        assessment_id: UUID,
        job_id: UUID,
    ) -> dict[str, Any]:
        context = await load_assessment_input(
            session,
            organization_id=organization_id,
            assessment_id=assessment_id,
            job_id=job_id,
        )
        await mark_assessment_running(session, context=context)

        stewardship_state = await load_stewardship_state(
            session,
            context=context,
        )
        threshold_state = await load_action_threshold_state(
            session,
            context=context,
        )
        carryover_conflicts = await load_carryover_conflicts(
            session,
            context=context,
        )
        bt_profile = await load_bt_target_profile(
            session,
            context=context,
        )

        global_checks = self._build_global_checks(
            context=context,
            stewardship_state=stewardship_state,
            threshold_state=threshold_state,
            carryover_conflicts=carryover_conflicts,
            bt_profile=bt_profile,
        )

        catalog_candidates = await discover_catalog_candidates(
            session,
            context=context,
        )
        registered_index = self._registered_candidate_index(
            catalog_candidates
        )
        candidates = append_requested_candidates(
            context=context,
            candidates=catalog_candidates,
        )
        global_checks.append(
            self._integrated_alternatives_check(candidates)
        )
        self._enrich_requested_mixtures(
            candidates=candidates,
            registered_index=registered_index,
        )

        mixture_rules = await load_mixture_rules(
            session,
            context=context,
        )
        candidate_checks: dict[UUID, list[CheckResult]] = defaultdict(list)

        for candidate in candidates:
            checks = candidate_checks[candidate.id]
            checks.extend(
                [
                    target_effectiveness(candidate),
                    product_registration(candidate),
                    label_use_pattern(candidate),
                    phenology_window(context, candidate),
                ]
            )

            checks.extend(
                await self._genetic_checks(
                    session,
                    context=context,
                    candidate=candidate,
                )
            )

            matched_mixture_rule = find_matching_mixture_rule(
                candidate,
                mixture_rules,
            )
            if matched_mixture_rule is not None:
                candidate.source_metadata.setdefault(
                    "rule_snapshots",
                    [],
                ).append(
                    {
                        "schema": "catalog",
                        "table": "mixture_rules",
                        "id": matched_mixture_rule["id"],
                        "content_hash_sha256": matched_mixture_rule.get(
                            "content_hash_sha256"
                        ),
                        "snapshot": matched_mixture_rule,
                    }
                )
            checks.append(
                mixture_compatibility(
                    candidate,
                    matched_mixture_rule,
                )
            )

            history_state = await load_application_history_state(
                session,
                context=context,
                candidate=candidate,
            )
            checks.append(
                application_history(
                    candidate,
                    history_state,
                    planned_at=context.planned_at,
                )
            )
            checks.append(self._resistance_management(candidate))

        await persist_input_snapshot(
            session,
            context=context,
            stewardship_state=stewardship_state,
            threshold_state=threshold_state,
        )
        candidate_decisions, expected_decision = (
            await persist_candidates_and_checks(
                session,
                context=context,
                candidates=candidates,
                global_checks=global_checks,
                candidate_checks=candidate_checks,
            )
        )

        for candidate in candidates:
            await persist_candidate_evidence(
                session,
                context=context,
                candidate=candidate,
            )

        await persist_rule_snapshots(
            session,
            context=context,
            candidates=candidates,
            stewardship_state=stewardship_state,
            threshold_state=threshold_state,
        )

        final_decision = await complete_assessment(
            session,
            context=context,
            candidates=candidates,
            candidate_decisions=candidate_decisions,
            expected_decision=expected_decision,
        )

        if final_decision != expected_decision.value:
            raise RuntimeError(
                "Database and Python decision aggregation diverged: "
                f"{final_decision} != {expected_decision.value}"
            )

        return {
            "assessment_id": str(context.assessment_id),
            "job_id": str(context.job_id),
            "final_decision": final_decision,
            "candidate_count": len(candidates),
            "global_check_count": len(global_checks),
            "candidate_check_count": sum(
                len(items)
                for items in candidate_checks.values()
            ),
        }

    def _build_global_checks(
        self,
        *,
        context: AssessmentInput,
        stewardship_state: dict[str, Any],
        threshold_state: dict[str, Any] | None,
        carryover_conflicts: list[dict[str, Any]],
        bt_profile: dict[str, Any] | None,
    ) -> list[CheckResult]:
        checks = [
            input_completeness(context),
            crop_cycle_state(context),
            cultivar_verification(context),
            technology_stack_verification(context),
            action_threshold(threshold_state),
            weather_window(context),
            carryover_check(carryover_conflicts),
            bt_target_profile(
                bt_profile,
                stack_present=context.technology_stack_id is not None,
            ),
        ]
        checks.extend(stewardship_checks(stewardship_state))
        return checks

    async def _genetic_checks(
        self,
        session: AsyncSession,
        *,
        context: AssessmentInput,
        candidate: Candidate,
    ) -> list[CheckResult]:
        if candidate.candidate_type == CandidateType.CONTROL_ACTION:
            return [
                trait_compatibility(candidate, None),
                *stack_application_rule(
                    context,
                    candidate,
                    None,
                ),
            ]

        if context.technology_stack_id is None:
            not_applicable = CheckResult(
                check_code="TRAIT_COMPATIBILITY",
                status=CheckStatus.NOT_APPLICABLE,
                severity=CheckSeverity.INFO,
                rule_effect=None,
                is_blocking=False,
                message_i18n=bilingual(
                    "Nenhum stack foi informado; a compatibilidade genética não se aplica.",
                    "No stack was provided; genetic compatibility does not apply.",
                ),
                candidate_id=candidate.id,
            )
            return [
                not_applicable,
                *stack_application_rule(
                    context,
                    candidate,
                    None,
                ),
            ]

        if candidate.candidate_type == CandidateType.MIXTURE:
            return await self._mixture_genetic_checks(
                session,
                context=context,
                candidate=candidate,
            )

        if candidate.active_ingredient_id is None:
            return [
                trait_compatibility(candidate, None),
                *stack_application_rule(context, candidate, None),
            ]

        compatibility = await load_trait_compatibility(
            session,
            context=context,
            active_ingredient_id=candidate.active_ingredient_id,
        )
        stack_rule = await load_stack_application_rule(
            session,
            context=context,
            active_ingredient_id=candidate.active_ingredient_id,
            application_mode=candidate.application_mode,
        )
        self._attach_rule_snapshot(
            candidate,
            schema="catalog",
            table_name="trait_active_ingredient_compatibilities",
            rule=compatibility,
        )
        self._attach_rule_snapshot(
            candidate,
            schema="catalog",
            table_name="technology_stack_application_rules",
            rule=stack_rule,
        )
        return [
            trait_compatibility(candidate, compatibility),
            *stack_application_rule(
                context,
                candidate,
                stack_rule,
            ),
        ]

    async def _mixture_genetic_checks(
        self,
        session: AsyncSession,
        *,
        context: AssessmentInput,
        candidate: Candidate,
    ) -> list[CheckResult]:
        ingredient_ids = [
            component.active_ingredient_id
            for component in candidate.components
            if component.active_ingredient_id is not None
        ]
        if not ingredient_ids:
            return [
                CheckResult(
                    check_code="TRAIT_COMPATIBILITY",
                    status=CheckStatus.NOT_APPLICABLE,
                    severity=CheckSeverity.INFO,
                    rule_effect=None,
                    is_blocking=False,
                    message_i18n=bilingual(
                        "A mistura não contém princípio ativo químico.",
                        "The mixture contains no chemical active ingredient.",
                    ),
                    candidate_id=candidate.id,
                ),
                CheckResult(
                    check_code="STACK_APPLICATION_MODE",
                    status=CheckStatus.NOT_APPLICABLE,
                    severity=CheckSeverity.INFO,
                    rule_effect=None,
                    is_blocking=False,
                    message_i18n=bilingual(
                        "A modalidade do stack não se aplica à mistura biológica.",
                        "The stack mode does not apply to the biological mixture.",
                    ),
                    candidate_id=candidate.id,
                ),
                CheckResult(
                    check_code="STACK_CUTOFF",
                    status=CheckStatus.NOT_APPLICABLE,
                    severity=CheckSeverity.INFO,
                    rule_effect=None,
                    is_blocking=False,
                    message_i18n=bilingual(
                        "O cut-off do stack não se aplica à mistura biológica.",
                        "The stack cut-off does not apply to the biological mixture.",
                    ),
                    candidate_id=candidate.id,
                ),
            ]

        compatibilities: list[dict[str, Any] | None] = []
        stack_rules: list[dict[str, Any] | None] = []
        for ingredient_id in ingredient_ids:
            compatibility = await load_trait_compatibility(
                session,
                context=context,
                active_ingredient_id=ingredient_id,
            )
            stack_rule = await load_stack_application_rule(
                session,
                context=context,
                active_ingredient_id=ingredient_id,
                application_mode=candidate.application_mode,
            )
            compatibilities.append(compatibility)
            stack_rules.append(stack_rule)
            self._attach_rule_snapshot(
                candidate,
                schema="catalog",
                table_name="trait_active_ingredient_compatibilities",
                rule=compatibility,
            )
            self._attach_rule_snapshot(
                candidate,
                schema="catalog",
                table_name="technology_stack_application_rules",
                rule=stack_rule,
            )

        combined_compatibility = self._worst_compatibility(
            compatibilities
        )
        trait_check = trait_compatibility(
            candidate,
            combined_compatibility,
        )

        mode_check, cutoff_check = self._aggregate_stack_rules(
            context=context,
            candidate=candidate,
            rules=stack_rules,
        )
        return [trait_check, mode_check, cutoff_check]

    def _aggregate_stack_rules(
        self,
        *,
        context: AssessmentInput,
        candidate: Candidate,
        rules: list[dict[str, Any] | None],
    ) -> tuple[CheckResult, CheckResult]:
        if not rules or any(rule is None for rule in rules):
            unknown = bilingual(
                "Uma ou mais regras do stack estão ausentes para a mistura.",
                "One or more stack rules are missing for the mixture.",
            )
            return (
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
            )

        concrete_rules = [rule for rule in rules if rule is not None]
        prohibited = any(
            str(rule["rule_effect"]) == "PROHIBIT"
            for rule in concrete_rules
        )
        mode_check = CheckResult(
            check_code="STACK_APPLICATION_MODE",
            status=(
                CheckStatus.FAILED
                if prohibited
                else CheckStatus.PASSED
            ),
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=(
                RuleEffect.PROHIBIT
                if prohibited
                else RuleEffect.ALLOW_WITH_CONDITIONS
            ),
            is_blocking=prohibited,
            message_i18n=bilingual(
                (
                    "As regras de modalidade da mistura foram atendidas."
                    if not prohibited
                    else "Uma regra do stack proíbe a modalidade da mistura."
                ),
                (
                    "Mixture mode rules were met."
                    if not prohibited
                    else "A stack rule prohibits the mixture mode."
                ),
            ),
            details={"rules": concrete_rules},
            candidate_id=candidate.id,
        )

        cutoff_ok = context.dae is not None and all(
            (
                rule.get("dae_start") is None
                or context.dae >= int(rule["dae_start"])
            )
            and (
                rule.get("dae_end") is None
                or context.dae <= int(rule["dae_end"])
            )
            for rule in concrete_rules
        )
        cutoff_check = CheckResult(
            check_code="STACK_CUTOFF",
            status=(
                CheckStatus.PASSED
                if cutoff_ok
                else (
                    CheckStatus.UNKNOWN
                    if context.dae is None
                    else CheckStatus.FAILED
                )
            ),
            severity=CheckSeverity.HARD_BLOCK,
            rule_effect=(
                RuleEffect.ALLOW_WITH_CONDITIONS
                if cutoff_ok
                else (
                    RuleEffect.UNKNOWN
                    if context.dae is None
                    else RuleEffect.PROHIBIT
                )
            ),
            is_blocking=not cutoff_ok,
            message_i18n=bilingual(
                (
                    "Todos os componentes atendem ao cut-off do stack."
                    if cutoff_ok
                    else "O cut-off da mistura não foi comprovado."
                ),
                (
                    "All components meet the stack cut-off."
                    if cutoff_ok
                    else "The mixture cut-off was not proven."
                ),
            ),
            details={
                "dae": context.dae,
                "rules": concrete_rules,
            },
            candidate_id=candidate.id,
        )
        return mode_check, cutoff_check

    def _registered_candidate_index(
        self,
        candidates: list[Candidate],
    ) -> dict[tuple[str, UUID, str | None], Candidate]:
        index: dict[tuple[str, UUID, str | None], Candidate] = {}
        for candidate in candidates:
            if candidate.active_ingredient_id is not None:
                index[
                    (
                        "ACTIVE_INGREDIENT",
                        candidate.active_ingredient_id,
                        candidate.application_mode,
                    )
                ] = candidate
            if candidate.biological_agent_id is not None:
                index[
                    (
                        "BIOLOGICAL_AGENT",
                        candidate.biological_agent_id,
                        candidate.application_mode,
                    )
                ] = candidate
        return index

    def _enrich_requested_mixtures(
        self,
        *,
        candidates: list[Candidate],
        registered_index: dict[tuple[str, UUID, str | None], Candidate],
    ) -> None:
        for candidate in candidates:
            if candidate.candidate_type != CandidateType.MIXTURE:
                continue

            source_candidates: list[Candidate] = []
            all_registered = True
            for component in candidate.components:
                if component.active_ingredient_id is not None:
                    key = (
                        "ACTIVE_INGREDIENT",
                        component.active_ingredient_id,
                        candidate.application_mode,
                    )
                elif component.biological_agent_id is not None:
                    key = (
                        "BIOLOGICAL_AGENT",
                        component.biological_agent_id,
                        candidate.application_mode,
                    )
                else:
                    continue

                source = registered_index.get(key)
                if source is None:
                    all_registered = False
                else:
                    source_candidates.append(source)

            starts = [
                source.source_metadata.get("dae_start")
                for source in source_candidates
                if source.source_metadata.get("dae_start") is not None
            ]
            ends = [
                source.source_metadata.get("dae_end")
                for source in source_candidates
                if source.source_metadata.get("dae_end") is not None
            ]

            candidate.source_metadata.update(
                {
                    "all_components_registered": all_registered,
                    "dae_start": max(starts) if starts else None,
                    "dae_end": min(ends) if ends else None,
                    "component_use_pattern_ids": [
                        str(source.source_use_pattern_id)
                        for source in source_candidates
                        if source.source_use_pattern_id
                    ],
                }
            )

    def _worst_compatibility(
        self,
        values: list[dict[str, Any] | None],
    ) -> dict[str, Any] | None:
        if not values or any(value is None for value in values):
            return None

        rank = {
            "COMPATIBLE": 1,
            "PARTIALLY_COMPATIBLE": 2,
            "UNKNOWN": 3,
            "NOT_COMPATIBLE": 4,
        }
        concrete = [value for value in values if value is not None]
        worst = max(
            concrete,
            key=lambda item: rank.get(
                str(item.get("compatibility_status")),
                3,
            ),
        )
        return {
            **worst,
            "component_compatibilities": concrete,
        }

    def _attach_rule_snapshot(
        self,
        candidate: Candidate,
        *,
        schema: str,
        table_name: str,
        rule: dict[str, Any] | None,
    ) -> None:
        if rule is None or rule.get("id") is None:
            return
        candidate.source_metadata.setdefault(
            "rule_snapshots",
            [],
        ).append(
            {
                "schema": schema,
                "table": table_name,
                "id": rule["id"],
                "content_hash_sha256": rule.get(
                    "content_hash_sha256"
                ),
                "snapshot": rule,
            }
        )

    def _integrated_alternatives_check(
        self,
        candidates: list[Candidate],
    ) -> CheckResult:
        count = sum(
            candidate.candidate_type == CandidateType.CONTROL_ACTION
            for candidate in candidates
        )
        if count:
            return CheckResult(
                check_code="INTEGRATED_ALTERNATIVES",
                status=CheckStatus.PASSED,
                severity=CheckSeverity.INFO,
                rule_effect=RuleEffect.ALLOW,
                is_blocking=False,
                message_i18n=bilingual(
                    "O catálogo retornou alternativas não químicas para comparação.",
                    "The catalog returned non-chemical alternatives for comparison.",
                ),
                details={"alternative_count": count},
            )

        return CheckResult(
            check_code="INTEGRATED_ALTERNATIVES",
            status=CheckStatus.WARNING,
            severity=CheckSeverity.WARNING,
            rule_effect=RuleEffect.RESTRICT,
            is_blocking=False,
            message_i18n=bilingual(
                "Nenhuma alternativa não química publicada foi encontrada para o contexto.",
                "No published non-chemical alternative was found for the context.",
            ),
            details={"alternative_count": 0},
        )

    def _resistance_management(
        self,
        candidate: Candidate,
    ) -> CheckResult:
        if candidate.candidate_type in {
            CandidateType.ACTIVE_INGREDIENT,
            CandidateType.MIXTURE,
        }:
            return CheckResult(
                check_code="RESISTANCE_MANAGEMENT",
                status=CheckStatus.WARNING,
                severity=CheckSeverity.WARNING,
                rule_effect=RuleEffect.ALLOW_WITH_CONDITIONS,
                is_blocking=False,
                message_i18n=bilingual(
                    "Revise rotação de mecanismos de ação e histórico antes da aplicação.",
                    "Review mode-of-action rotation and history before application.",
                ),
                candidate_id=candidate.id,
            )

        return CheckResult(
            check_code="RESISTANCE_MANAGEMENT",
            status=CheckStatus.PASSED,
            severity=CheckSeverity.INFO,
            rule_effect=RuleEffect.ALLOW,
            is_blocking=False,
            message_i18n=bilingual(
                "A alternativa integrada reduz dependência exclusiva de controle químico.",
                "The integrated alternative reduces exclusive dependence on chemical control.",
            ),
            candidate_id=candidate.id,
        )
