from __future__ import annotations

from datetime import date
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.fields import FieldBoundaryInput


class StewardshipPlanCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    technology_stack_id: UUID
    stewardship_program_revision_id: UUID
    summary: dict[str, Any] = Field(default_factory=dict)


class RefugeAreaCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    refuge_type: Literal[
        "IN_FIELD",
        "ADJACENT",
        "EXTERNAL_LINKED_FIELD",
        "PERIMETER",
        "BLOCK",
        "STRIP",
        "OTHER",
    ]
    linked_crop_cycle_id: UUID | None = None
    cultivar_id: UUID | None = None
    technology_stack_id: UUID | None = None
    planting_date: date | None = None
    declared_area_ha: float | None = Field(default=None, gt=0)
    geometry: FieldBoundaryInput
    notes_i18n: dict[str, str] | None = None


class StewardshipStatusResponse(BaseModel):
    stewardship_plan_id: UUID
    crop_cycle_id: UUID
    technology_stack_id: UUID
    status: str
    refuge_percentage: float | None = None
    minimum_distance_m: float | None = None
    spatial_status: str | None = None
