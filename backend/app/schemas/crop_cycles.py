from __future__ import annotations

from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.schemas.fields import FieldBoundaryInput

CropCycleStatus = Literal[
    "DRAFT",
    "PLANNED",
    "ACTIVE",
    "HARVESTED",
    "CANCELED",
    "ARCHIVED",
]


class CropCycleCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    field_id: UUID
    crop_id: UUID
    cultivar_id: UUID | None = None
    technology_stack_id: UUID | None = None
    season_code: str = Field(min_length=2, max_length=50)
    status: CropCycleStatus = "DRAFT"
    planting_date: date | None = None
    emergence_at: datetime | None = None
    harvest_date: date | None = None
    timezone: str = Field(default="America/Sao_Paulo", min_length=3, max_length=64)
    planned_population_ha: float | None = Field(default=None, gt=0)
    row_spacing_m: float | None = Field(default=None, gt=0)
    irrigated: bool | None = None
    notes_i18n: dict[str, str] | None = None
    planting_area: FieldBoundaryInput | None = None

    @model_validator(mode="after")
    def active_cycle_requires_crop_details(self) -> CropCycleCreate:
        if self.status in {"ACTIVE", "HARVESTED"}:
            if self.cultivar_id is None:
                raise ValueError("cultivar_id is required for active or harvested cycles")
            if self.planting_date is None or self.emergence_at is None:
                raise ValueError(
                    "planting_date and emergence_at are required for active or harvested cycles"
                )
        return self


class CropCycleUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    cultivar_id: UUID | None = None
    technology_stack_id: UUID | None = None
    status: CropCycleStatus | None = None
    planting_date: date | None = None
    emergence_at: datetime | None = None
    harvest_date: date | None = None
    planned_population_ha: float | None = Field(default=None, gt=0)
    row_spacing_m: float | None = Field(default=None, gt=0)
    irrigated: bool | None = None
    notes_i18n: dict[str, str] | None = None


class CropCycleResponse(BaseModel):
    id: UUID
    field_id: UUID
    crop_id: UUID
    cultivar_id: UUID | None = None
    technology_stack_id: UUID | None = None
    season_code: str
    status: str
    planting_date: date | None = None
    emergence_at: datetime | None = None
    harvest_date: date | None = None
    timezone: str
    cultivar_verification: str
    stack_verification: str
    dae: int | None = None
