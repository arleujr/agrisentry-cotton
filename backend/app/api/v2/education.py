from __future__ import annotations

from collections import OrderedDict
from typing import Any
from uuid import UUID

from fastapi import APIRouter, Query

from app.api.dependencies import TenantSessionDep
from app.repositories.education import (
    get_article_by_slug,
    get_target_detail,
    list_stage_guide_rows,
)
from app.schemas.education import (
    StageGuideStage,
    StageGuideTarget,
    TargetDetailResponse,
)

router = APIRouter(prefix="/education", tags=["education"])


@router.get("/stage-guide", response_model=list[StageGuideStage])
async def read_stage_guide(
    crop_id: UUID,
    session: TenantSessionDep,
    crop_stage_id: UUID | None = Query(default=None),
    target_category: str | None = Query(default=None, max_length=50),
) -> list[StageGuideStage]:
    rows = await list_stage_guide_rows(
        session,
        crop_id=crop_id,
        crop_stage_id=crop_stage_id,
        target_category=(target_category.upper() if target_category else None),
    )

    grouped: OrderedDict[UUID, dict[str, Any]] = OrderedDict()
    for row in rows:
        stage_id = row["crop_stage_id"]
        stage = grouped.setdefault(
            stage_id,
            {
                "crop_stage_id": stage_id,
                "stage_code": row["stage_code"],
                "display_order": row["stage_display_order"],
                "names_i18n": row["stage_names_i18n"],
                "descriptions_i18n": row["stage_descriptions_i18n"],
                "dae_start": row["dae_start"],
                "dae_end": row["dae_end"],
                "targets": [],
            },
        )
        stage["targets"].append(
            StageGuideTarget.model_validate(
                {
                    "card_id": row["card_id"],
                    "biological_target_id": row["biological_target_id"],
                    "target_category": str(row["target_category"]),
                    "scientific_name": row["scientific_name"],
                    "canonical_code": row["canonical_code"],
                    "common_names_i18n": row["common_names_i18n"],
                    "identification_i18n": row["identification_i18n"],
                    "symptoms_i18n": row["symptoms_i18n"],
                    "damage_i18n": row["damage_i18n"],
                    "target_window_type": str(row["target_window_type"]),
                    "prominence_rank": row["prominence_rank"],
                    "headline_i18n": row["headline_i18n"],
                    "guidance_i18n": row["guidance_i18n"],
                    "article_slug": row["article_slug"],
                    "hero_media_url": row["hero_media_url"],
                    "hero_thumbnail_url": row["hero_thumbnail_url"],
                    "hero_alt_text_i18n": row["hero_alt_text_i18n"],
                }
            )
        )

    return [StageGuideStage.model_validate(stage) for stage in grouped.values()]


@router.get("/targets/{target_id}", response_model=TargetDetailResponse)
async def read_target_education_detail(
    target_id: UUID,
    session: TenantSessionDep,
    crop_id: UUID | None = Query(default=None),
) -> TargetDetailResponse:
    return TargetDetailResponse.model_validate(
        await get_target_detail(
            session,
            target_id=target_id,
            crop_id=crop_id,
        )
    )


@router.get("/articles/{slug}")
async def read_education_article(
    slug: str,
    session: TenantSessionDep,
) -> dict[str, Any]:
    return await get_article_by_slug(session, slug=slug)
