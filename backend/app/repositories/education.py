from __future__ import annotations

from typing import Any
from uuid import UUID

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.errors import NotFoundError


async def list_stage_guide_rows(
    session: AsyncSession,
    *,
    crop_id: UUID,
    crop_stage_id: UUID | None,
    target_category: str | None,
) -> list[dict[str, Any]]:
    rows = (
        await session.execute(
            text(
                """
                SELECT
                    card_id,
                    crop_stage_id,
                    stage_code,
                    stage_display_order,
                    stage_names_i18n,
                    stage_descriptions_i18n,
                    dae_start,
                    dae_end,
                    biological_target_id,
                    target_category,
                    scientific_name,
                    canonical_code,
                    common_names_i18n,
                    identification_i18n,
                    symptoms_i18n,
                    damage_i18n,
                    target_window_type,
                    prominence_rank,
                    headline_i18n,
                    guidance_i18n,
                    article_slug,
                    hero_media_url,
                    hero_thumbnail_url,
                    hero_alt_text_i18n
                FROM education.stage_guide_view
                WHERE crop_id = :crop_id
                  AND (
                      CAST(:crop_stage_id AS UUID) IS NULL
                      OR crop_stage_id = CAST(:crop_stage_id AS UUID)
                  )
                  AND (
                      CAST(:target_category AS TEXT) IS NULL
                      OR target_category::TEXT = CAST(:target_category AS TEXT)
                  )
                ORDER BY
                    stage_display_order,
                    prominence_rank DESC,
                    common_names_i18n ->> 'pt-BR'
                """
            ),
            {
                "crop_id": crop_id,
                "crop_stage_id": crop_stage_id,
                "target_category": target_category,
            },
        )
    ).mappings().all()
    return [dict(row) for row in rows]


async def get_target_detail(
    session: AsyncSession,
    *,
    target_id: UUID,
    crop_id: UUID | None,
) -> dict[str, Any]:
    target = (
        await session.execute(
            text(
                """
                SELECT
                    id,
                    category,
                    scientific_name,
                    canonical_code,
                    common_names_i18n,
                    descriptions_i18n,
                    identification_i18n,
                    symptoms_i18n,
                    damage_i18n,
                    lifecycle_i18n,
                    taxonomy_metadata
                FROM agronomy.current_biological_targets
                WHERE id = :target_id
                """
            ),
            {"target_id": target_id},
        )
    ).mappings().one_or_none()
    if target is None:
        raise NotFoundError("Biological target not found")

    media_rows = (
        await session.execute(
            text(
                """
                SELECT
                    media.id,
                    media.media_kind,
                    media.storage_url,
                    media.thumbnail_url,
                    media.alt_text_i18n,
                    media.captions_i18n,
                    media.attribution_i18n,
                    media.license_code,
                    link.media_role,
                    link.life_stage_code,
                    link.display_order
                FROM education.target_media AS link
                JOIN education.current_media_assets AS media
                  ON media.id = link.media_asset_id
                WHERE link.biological_target_id = :target_id
                ORDER BY link.display_order
                """
            ),
            {"target_id": target_id},
        )
    ).mappings().all()

    article_rows = (
        await session.execute(
            text(
                """
                SELECT
                    id,
                    slug,
                    article_kind,
                    title_i18n,
                    summary_i18n,
                    key_points
                FROM education.current_articles
                WHERE biological_target_id = :target_id
                  AND (CAST(:crop_id AS UUID) IS NULL OR crop_id = CAST(:crop_id AS UUID))
                ORDER BY article_kind, slug
                """
            ),
            {"target_id": target_id, "crop_id": crop_id},
        )
    ).mappings().all()

    integrated_rows = (
        await session.execute(
            text(
                """
                SELECT
                    'CONTROL_ACTION' AS option_type,
                    action.id AS option_id,
                    method.method_type::TEXT AS control_method,
                    action.code,
                    action.names_i18n,
                    action.descriptions_i18n,
                    action.instructions_i18n,
                    rule.efficacy_level::TEXT AS efficacy_level,
                    rule.rule_effect::TEXT AS rule_effect,
                    rule.conditions_i18n,
                    rule.rationale_i18n,
                    rule.crop_stage_id
                FROM agronomy.target_crop_relations AS relation
                JOIN agronomy.target_control_rules AS rule
                  ON rule.target_crop_relation_id = relation.id
                JOIN agronomy.current_control_actions AS action
                  ON action.id = rule.control_action_id
                JOIN agronomy.control_methods AS method
                  ON method.id = action.control_method_id
                WHERE relation.biological_target_id = :target_id
                  AND (CAST(:crop_id AS UUID) IS NULL OR relation.crop_id = CAST(:crop_id AS UUID))
                  AND rule.status = 'PUBLISHED'
                  AND (
                      rule.valid_from IS NULL
                      OR rule.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      rule.valid_until IS NULL
                      OR rule.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY method.method_type, action.code
                """
            ),
            {"target_id": target_id, "crop_id": crop_id},
        )
    ).mappings().all()

    chemical_rows = (
        await session.execute(
            text(
                """
                SELECT DISTINCT
                    'ACTIVE_INGREDIENT' AS option_type,
                    ingredient.id AS option_id,
                    'CHEMICAL' AS control_method,
                    ingredient.canonical_name AS code,
                    ingredient.display_names_i18n AS names_i18n,
                    ingredient.descriptions_i18n,
                    NULL::JSONB AS instructions_i18n,
                    'REGISTERED_USE_PATTERN' AS efficacy_level,
                    'ALLOW_WITH_CONDITIONS' AS rule_effect,
                    use_pattern.conditions_i18n,
                    use_pattern.restrictions_i18n AS rationale_i18n,
                    use_pattern.start_stage_id AS crop_stage_id,
                    use_pattern.application_mode::TEXT AS application_mode,
                    use_pattern.dae_start,
                    use_pattern.dae_end
                FROM catalog.registered_use_patterns AS use_pattern
                JOIN catalog.product_active_ingredients AS composition
                  ON composition.product_formulation_id =
                     use_pattern.product_formulation_id
                JOIN catalog.current_active_ingredients AS ingredient
                  ON ingredient.id = composition.active_ingredient_id
                JOIN catalog.label_versions AS label
                  ON label.id = use_pattern.label_version_id
                JOIN catalog.product_registrations AS registration
                  ON registration.id = label.product_registration_id
                WHERE use_pattern.biological_target_id = :target_id
                  AND (
                      CAST(:crop_id AS UUID) IS NULL
                      OR use_pattern.crop_id = CAST(:crop_id AS UUID)
                  )
                  AND use_pattern.status = 'PUBLISHED'
                  AND label.status = 'PUBLISHED'
                  AND registration.status = 'ACTIVE'
                  AND (
                      use_pattern.valid_from IS NULL
                      OR use_pattern.valid_from <= CURRENT_TIMESTAMP
                  )
                  AND (
                      use_pattern.valid_until IS NULL
                      OR use_pattern.valid_until > CURRENT_TIMESTAMP
                  )
                ORDER BY ingredient.canonical_name
                """
            ),
            {"target_id": target_id, "crop_id": crop_id},
        )
    ).mappings().all()

    result = dict(target)
    result["media"] = [dict(row) for row in media_rows]
    result["articles"] = [dict(row) for row in article_rows]
    result["control_options"] = [
        dict(row) for row in [*integrated_rows, *chemical_rows]
    ]
    return result


async def get_article_by_slug(
    session: AsyncSession,
    *,
    slug: str,
) -> dict[str, Any]:
    article = (
        await session.execute(
            text(
                """
                SELECT
                    id,
                    slug,
                    article_kind,
                    crop_id,
                    biological_target_id,
                    revision_id,
                    title_i18n,
                    summary_i18n,
                    body_markdown_i18n,
                    key_points,
                    catalog_version
                FROM education.current_articles
                WHERE slug = :slug
                """
            ),
            {"slug": slug},
        )
    ).mappings().one_or_none()
    if article is None:
        raise NotFoundError("Knowledge article not found")

    media = (
        await session.execute(
            text(
                """
                SELECT
                    asset.id,
                    asset.media_kind,
                    asset.storage_url,
                    asset.thumbnail_url,
                    asset.alt_text_i18n,
                    asset.captions_i18n,
                    asset.attribution_i18n,
                    asset.license_code,
                    link.media_role,
                    link.display_order
                FROM education.article_media AS link
                JOIN education.current_media_assets AS asset
                  ON asset.id = link.media_asset_id
                WHERE link.article_revision_id = :revision_id
                ORDER BY link.display_order
                """
            ),
            {"revision_id": article["revision_id"]},
        )
    ).mappings().all()

    result = dict(article)
    result["media"] = [dict(row) for row in media]
    return result
