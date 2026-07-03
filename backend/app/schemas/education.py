from __future__ import annotations

from typing import Any
from uuid import UUID

from pydantic import BaseModel, Field


class StageGuideTarget(BaseModel):
    card_id: UUID
    biological_target_id: UUID
    target_category: str
    scientific_name: str | None = None
    canonical_code: str
    common_names_i18n: dict[str, str]
    identification_i18n: dict[str, str] | None = None
    symptoms_i18n: dict[str, str] | None = None
    damage_i18n: dict[str, str] | None = None
    target_window_type: str
    prominence_rank: int
    headline_i18n: dict[str, str] | None = None
    guidance_i18n: dict[str, str] | None = None
    article_slug: str | None = None
    hero_media_url: str | None = None
    hero_thumbnail_url: str | None = None
    hero_alt_text_i18n: dict[str, str] | None = None


class StageGuideStage(BaseModel):
    crop_stage_id: UUID
    stage_code: str
    display_order: int
    names_i18n: dict[str, str]
    descriptions_i18n: dict[str, str] | None = None
    dae_start: int | None = None
    dae_end: int | None = None
    targets: list[StageGuideTarget] = Field(default_factory=list)


class TargetDetailResponse(BaseModel):
    id: UUID
    category: str
    scientific_name: str | None = None
    canonical_code: str
    common_names_i18n: dict[str, str]
    descriptions_i18n: dict[str, str] | None = None
    identification_i18n: dict[str, str] | None = None
    symptoms_i18n: dict[str, str] | None = None
    damage_i18n: dict[str, str] | None = None
    lifecycle_i18n: dict[str, str] | None = None
    taxonomy_metadata: dict[str, Any] = Field(default_factory=dict)
    media: list[dict[str, Any]] = Field(default_factory=list)
    articles: list[dict[str, Any]] = Field(default_factory=list)
    control_options: list[dict[str, Any]] = Field(default_factory=list)
