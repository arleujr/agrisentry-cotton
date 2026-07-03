from __future__ import annotations

from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

GeometrySource = Literal[
    "DRAWN",
    "IMPORTED_GEOJSON",
    "IMPORTED_SHAPEFILE",
    "GNSS",
    "EXTERNAL_PROVIDER",
    "SYSTEM_DERIVED",
    "OTHER",
]


class GeoJSONGeometry(BaseModel):
    model_config = ConfigDict(extra="allow")

    type: Literal["Polygon", "MultiPolygon"]
    coordinates: list[Any]

    @field_validator("coordinates")
    @classmethod
    def coordinates_must_not_be_empty(cls, value: list[Any]) -> list[Any]:
        if not value:
            raise ValueError("GeoJSON coordinates cannot be empty")
        return value


class FieldBoundaryInput(BaseModel):
    model_config = ConfigDict(extra="forbid")

    geometry: GeoJSONGeometry
    source: GeometrySource = "DRAWN"
    source_metadata: dict[str, Any] = Field(default_factory=dict)


class FieldCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=2, max_length=200)
    external_code: str | None = Field(default=None, max_length=100)
    jurisdiction_code: str = Field(default="BR", min_length=2, max_length=32)
    timezone: str = Field(default="America/Sao_Paulo", min_length=3, max_length=64)
    declared_area_ha: float | None = Field(default=None, gt=0)
    description_i18n: dict[str, str] | None = None
    metadata: dict[str, Any] = Field(default_factory=dict)
    boundary: FieldBoundaryInput | None = None


class FieldUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str | None = Field(default=None, min_length=2, max_length=200)
    external_code: str | None = Field(default=None, max_length=100)
    timezone: str | None = Field(default=None, min_length=3, max_length=64)
    declared_area_ha: float | None = Field(default=None, gt=0)
    registration_status: Literal["DRAFT", "ACTIVE", "ARCHIVED"] | None = None
    description_i18n: dict[str, str] | None = None
    metadata: dict[str, Any] | None = None


class FieldResponse(BaseModel):
    id: UUID
    name: str
    external_code: str | None = None
    jurisdiction_code: str
    timezone: str
    registration_status: str
    description_i18n: dict[str, str] | None = None
    metadata: dict[str, Any] = Field(default_factory=dict)
    declared_area_ha: float | None = None
    calculated_area_ha: float | None = None
    boundary_id: UUID | None = None
    boundary_geojson: dict[str, Any] | None = None
    current_crop_cycle_id: UUID | None = None
    current_crop_id: UUID | None = None
    current_cultivar_id: UUID | None = None
    current_technology_stack_id: UUID | None = None
    current_season_code: str | None = None
    current_cycle_status: str | None = None
