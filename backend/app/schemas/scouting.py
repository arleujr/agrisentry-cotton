from __future__ import annotations

from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, model_validator


class ScoutingSessionCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    started_at: datetime
    status: Literal["DRAFT", "IN_PROGRESS", "COMPLETED", "CANCELED"] = "IN_PROGRESS"
    completed_at: datetime | None = None
    method_summary: dict[str, Any] = Field(default_factory=dict)
    weather_snapshot: dict[str, Any] | None = None
    notes_i18n: dict[str, str] | None = None

    @model_validator(mode="after")
    def completed_session_requires_timestamp(self) -> ScoutingSessionCreate:
        if self.status == "COMPLETED" and self.completed_at is None:
            raise ValueError("completed_at is required when status is COMPLETED")
        return self


class ObservationMeasurementCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    monitoring_metric_id: UUID
    numeric_value: float | None = None
    integer_value: int | None = None
    boolean_value: bool | None = None
    ordinal_value: str | None = Field(default=None, max_length=100)
    sample_count: int | None = Field(default=None, gt=0)
    unit_code_override: str | None = Field(default=None, max_length=50)

    @model_validator(mode="after")
    def exactly_one_measurement_value(self) -> ObservationMeasurementCreate:
        values = [
            self.numeric_value,
            self.integer_value,
            self.boolean_value,
            self.ordinal_value,
        ]
        if sum(value is not None for value in values) != 1:
            raise ValueError("Exactly one measurement value is required")
        return self


class ScoutingObservationCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    biological_target_id: UUID
    sampling_method_id: UUID | None = None
    observation_state: Literal["DETECTED", "NOT_DETECTED", "RESOLVED", "UNKNOWN"] = (
        "DETECTED"
    )
    observed_at: datetime
    longitude: float | None = Field(default=None, ge=-180, le=180)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    evidence_metadata: dict[str, Any] = Field(default_factory=dict)
    notes_i18n: dict[str, str] | None = None
    measurements: list[ObservationMeasurementCreate] = Field(default_factory=list, max_length=50)

    @model_validator(mode="after")
    def coordinate_pair_is_required(self) -> ScoutingObservationCreate:
        if (self.longitude is None) != (self.latitude is None):
            raise ValueError("longitude and latitude must be provided together")
        return self


class ScoutingSessionResponse(BaseModel):
    id: UUID
    crop_cycle_id: UUID
    status: str
    started_at: datetime
    completed_at: datetime | None = None
    observation_count: int = 0
    detected_count: int = 0


class ScoutingObservationResponse(BaseModel):
    id: UUID
    scouting_session_id: UUID
    biological_target_id: UUID
    sampling_method_id: UUID | None = None
    observation_state: str
    observed_at: datetime
    point_geojson: dict[str, Any] | None = None
    evidence_metadata: dict[str, Any] = Field(default_factory=dict)
    notes_i18n: dict[str, str] | None = None
    measurements: list[dict[str, Any]] = Field(default_factory=list)
