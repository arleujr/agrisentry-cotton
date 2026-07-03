from __future__ import annotations

from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.schemas.assessments import ApplicationMode

ComponentType = Literal[
    "ACTIVE_INGREDIENT",
    "BIOLOGICAL_AGENT",
    "ADJUVANT",
    "FERTILIZER",
    "WATER_CONDITIONER",
    "OTHER",
]


class ApplicationComponentCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    component_type: ComponentType
    active_ingredient_id: UUID | None = None
    biological_agent_id: UUID | None = None
    registered_use_pattern_id: UUID | None = None
    external_component_code: str | None = Field(default=None, max_length=150)
    rate_metadata: dict[str, Any] = Field(default_factory=dict)

    @model_validator(mode="after")
    def validate_reference(self) -> ApplicationComponentCreate:
        references = [
            self.active_ingredient_id,
            self.biological_agent_id,
            self.external_component_code,
        ]
        if sum(item is not None for item in references) != 1:
            raise ValueError("Exactly one component reference is required")

        if self.component_type == "ACTIVE_INGREDIENT" and self.active_ingredient_id is None:
            raise ValueError("active_ingredient_id is required")
        if self.component_type == "BIOLOGICAL_AGENT" and self.biological_agent_id is None:
            raise ValueError("biological_agent_id is required")
        return self


class FieldApplicationCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    assessment_id: UUID | None = None
    status: Literal["PLANNED", "IN_PROGRESS", "COMPLETED", "CANCELED", "FAILED"] = (
        "PLANNED"
    )
    application_mode: ApplicationMode
    planned_at: datetime | None = None
    applied_at: datetime | None = None
    treated_area_ha: float | None = Field(default=None, gt=0)
    weather_snapshot: dict[str, Any] | None = None
    equipment_snapshot: dict[str, Any] | None = None
    notes_i18n: dict[str, str] | None = None
    components: list[ApplicationComponentCreate] = Field(min_length=1, max_length=30)


class FieldApplicationResponse(BaseModel):
    id: UUID
    crop_cycle_id: UUID
    assessment_id: UUID | None = None
    status: str
    application_mode: str
    planned_at: datetime | None = None
    applied_at: datetime | None = None
    treated_area_ha: float | None = None
    components: list[dict[str, Any]] = Field(default_factory=list)
