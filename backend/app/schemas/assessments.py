from __future__ import annotations

from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator

ApplicationMode = Literal[
    "SEED_TREATMENT",
    "PRE_PLANT",
    "BURNDOWN",
    "PRE_EMERGENCE",
    "POST_EMERGENCE_BROADCAST",
    "OVER_THE_TOP",
    "DIRECTED_SPRAY",
    "HOODED_SPRAY",
    "LAYBY",
    "SPOT_APPLICATION",
    "SOIL_APPLICATION",
    "FOLIAR_APPLICATION",
    "CHEMIGATION",
    "DESICCATION",
    "DEFOLIATION",
    "OTHER",
]


class RequestedCandidate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    active_ingredient_id: UUID | None = None
    biological_agent_id: UUID | None = None
    control_action_id: UUID | None = None
    application_mode: ApplicationMode | None = None

    @model_validator(mode="after")
    def exactly_one_reference(self) -> RequestedCandidate:
        references = [
            self.active_ingredient_id,
            self.biological_agent_id,
            self.control_action_id,
        ]
        if sum(item is not None for item in references) != 1:
            raise ValueError("Exactly one candidate reference is required")
        return self



class RequestedMixtureComponent(BaseModel):
    model_config = ConfigDict(extra="forbid")

    active_ingredient_id: UUID | None = None
    biological_agent_id: UUID | None = None
    external_component_code: str | None = Field(default=None, max_length=150)

    @model_validator(mode="after")
    def exactly_one_reference(self) -> RequestedMixtureComponent:
        references = [
            self.active_ingredient_id,
            self.biological_agent_id,
            self.external_component_code,
        ]
        if sum(item is not None for item in references) != 1:
            raise ValueError("Exactly one mixture-component reference is required")
        return self


class RequestedMixture(BaseModel):
    model_config = ConfigDict(extra="forbid")

    components: list[RequestedMixtureComponent] = Field(min_length=2, max_length=10)
    application_mode: ApplicationMode | None = None


class AssessmentCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    biological_target_id: UUID
    scouting_observation_id: UUID | None = None
    application_mode: ApplicationMode | None = None
    planned_at: datetime | None = None
    requested_candidates: list[RequestedCandidate] = Field(
        default_factory=list,
        max_length=50,
    )
    requested_mixtures: list[RequestedMixture] = Field(
        default_factory=list,
        max_length=20,
    )
    weather_snapshot: dict[str, Any] | None = None
    notes: str | None = Field(default=None, max_length=2000)


class AssessmentAccepted(BaseModel):
    assessment_id: UUID
    job_id: UUID
    status: Literal["QUEUED"]
    status_url: str
    replayed: bool = False


class AssessmentStatusResponse(BaseModel):
    assessment_id: UUID
    crop_cycle_id: UUID
    biological_target_id: UUID
    status: str
    final_decision: str | None = None
    decision_summary_i18n: dict[str, str] | None = None
    job_id: UUID | None = None
    job_status: str | None = None
    failure_code: str | None = None
    failure_message: str | None = None
    created_at: datetime
    completed_at: datetime | None = None


class CheckResultResponse(BaseModel):
    check_code: str
    status: str
    severity: str
    rule_effect: str | None = None
    is_blocking: bool
    message_i18n: dict[str, str]
    details: dict[str, Any] = Field(default_factory=dict)


class CandidateResponse(BaseModel):
    candidate_id: UUID
    sequence_no: int
    candidate_type: str
    active_ingredient_id: UUID | None = None
    biological_agent_id: UUID | None = None
    control_action_id: UUID | None = None
    application_mode: str | None = None
    decision: str | None = None
    score: float | None = None
    summary_i18n: dict[str, str] | None = None
    checks: list[CheckResultResponse] = Field(default_factory=list)


class AssessmentDetailResponse(AssessmentStatusResponse):
    request_payload: dict[str, Any]
    normalized_input: dict[str, Any] | None = None
    result_document: dict[str, Any] | None = None
    candidates: list[CandidateResponse] = Field(default_factory=list)
