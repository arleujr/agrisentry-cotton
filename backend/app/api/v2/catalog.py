from __future__ import annotations

from typing import Any
from uuid import UUID

from fastapi import APIRouter, Query
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.dependencies import TenantSessionDep
from app.cache import cache_json, get_cached_json

router = APIRouter(prefix="/catalog", tags=["catalog"])


async def _cached_query(
    session: AsyncSession,
    *,
    cache_key: str,
    sql: str,
    parameters: dict[str, Any],
    ttl_seconds: int = 300,
) -> list[dict[str, Any]]:
    cached = await get_cached_json(cache_key)
    if cached is not None:
        return list(cached)

    rows = (await session.execute(text(sql), parameters)).mappings().all()
    payload = [dict(row) for row in rows]
    await cache_json(cache_key, payload, ttl_seconds=ttl_seconds)
    return payload


@router.get("/crops")
async def list_crops(
    session: TenantSessionDep,
) -> list[dict[str, Any]]:
    return await _cached_query(
        session,
        cache_key="catalog:crops:current",
        sql="""
            SELECT
                id,
                code,
                scientific_name,
                names_i18n,
                descriptions_i18n,
                catalog_version
            FROM catalog.current_crops
            ORDER BY names_i18n ->> 'pt-BR', code
        """,
        parameters={},
    )


@router.get("/companies")
async def list_companies(
    session: TenantSessionDep,
    q: str | None = Query(default=None, max_length=100),
) -> list[dict[str, Any]]:
    normalized_q = (q or "").strip().lower()
    return await _cached_query(
        session,
        cache_key=f"catalog:companies:q={normalized_q}",
        sql="""
            SELECT
                id,
                canonical_name,
                country_code,
                website_url,
                trade_names_i18n,
                descriptions_i18n,
                catalog_version
            FROM catalog.current_companies
            WHERE :query = ''
               OR lower(canonical_name) LIKE '%' || :query || '%'
               OR lower(COALESCE(trade_names_i18n ->> 'pt-BR', ''))
                  LIKE '%' || :query || '%'
            ORDER BY canonical_name
            LIMIT 200
        """,
        parameters={"query": normalized_q},
    )


@router.get("/cultivars")
async def list_cultivars(
    session: TenantSessionDep,
    crop_id: UUID | None = Query(default=None),
    company_id: UUID | None = Query(default=None),
    q: str | None = Query(default=None, max_length=100),
    limit: int = Query(default=100, ge=1, le=300),
    offset: int = Query(default=0, ge=0),
) -> list[dict[str, Any]]:
    normalized_q = (q or "").strip().lower()
    cache_key = (
        "catalog:cultivars:"
        f"crop={crop_id}:company={company_id}:q={normalized_q}:"
        f"limit={limit}:offset={offset}"
    )
    return await _cached_query(
        session,
        cache_key=cache_key,
        sql="""
            SELECT
                cultivar.id,
                cultivar.crop_id,
                cultivar.canonical_denomination,
                cultivar.internal_code,
                cultivar.maturity_group,
                cultivar.cycle_days_min,
                cultivar.cycle_days_max,
                cultivar.descriptions_i18n,
                cultivar.plant_architecture_i18n,
                cultivar.growth_habit_i18n,
                cultivar.agronomic_profile,
                cultivar.fiber_profile,
                cultivar.catalog_version,
                COALESCE(company_data.companies, '[]'::JSONB) AS companies,
                COALESCE(stack_data.technology_stacks, '[]'::JSONB)
                    AS technology_stacks
            FROM catalog.current_cultivars AS cultivar
            LEFT JOIN LATERAL (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'company_id', company.id,
                        'canonical_name', company.canonical_name,
                        'role', role.role,
                        'jurisdiction_code', role.jurisdiction_code
                    )
                    ORDER BY company.canonical_name
                ) AS companies
                FROM catalog.cultivar_company_roles AS role
                JOIN catalog.companies AS company
                  ON company.id = role.company_id
                WHERE role.cultivar_id = cultivar.id
                  AND (
                      role.valid_from <= CURRENT_DATE
                      AND (
                          role.valid_until IS NULL
                          OR role.valid_until >= CURRENT_DATE
                      )
                  )
            ) AS company_data ON TRUE
            LEFT JOIN LATERAL (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'technology_stack_id', stack.id,
                        'code', stack.code,
                        'names_i18n', stack.names_i18n,
                        'verification_status', link.verification_status
                    )
                    ORDER BY stack.code
                ) AS technology_stacks
                FROM catalog.cultivar_technology_stacks AS link
                JOIN catalog.current_technology_stacks AS stack
                  ON stack.id = link.technology_stack_id
                WHERE link.cultivar_id = cultivar.id
                  AND link.verification_status IN ('APPROVED', 'PUBLISHED')
                  AND link.valid_from <= CURRENT_DATE
                  AND (
                      link.valid_until IS NULL
                      OR link.valid_until >= CURRENT_DATE
                  )
            ) AS stack_data ON TRUE
            WHERE (
                CAST(:crop_id AS UUID) IS NULL
                OR cultivar.crop_id = CAST(:crop_id AS UUID)
            )
              AND (
                  CAST(:company_id AS UUID) IS NULL
                  OR EXISTS (
                      SELECT 1
                      FROM catalog.cultivar_company_roles AS selected_role
                      WHERE selected_role.cultivar_id = cultivar.id
                        AND selected_role.company_id = CAST(:company_id AS UUID)
                        AND selected_role.valid_from <= CURRENT_DATE
                        AND (
                            selected_role.valid_until IS NULL
                            OR selected_role.valid_until >= CURRENT_DATE
                        )
                  )
              )
              AND (
                  :query = ''
                  OR lower(cultivar.canonical_denomination)
                     LIKE '%' || :query || '%'
                  OR lower(COALESCE(cultivar.internal_code, ''))
                     LIKE '%' || :query || '%'
              )
            ORDER BY cultivar.canonical_denomination
            LIMIT :limit
            OFFSET :offset
        """,
        parameters={
            "crop_id": crop_id,
            "company_id": company_id,
            "query": normalized_q,
            "limit": limit,
            "offset": offset,
        },
    )


@router.get("/technology-stacks")
async def list_technology_stacks(
    session: TenantSessionDep,
    crop_id: UUID | None = Query(default=None),
    cultivar_id: UUID | None = Query(default=None),
    q: str | None = Query(default=None, max_length=100),
) -> list[dict[str, Any]]:
    normalized_q = (q or "").strip().lower()
    cache_key = (
        "catalog:technology-stacks:"
        f"crop={crop_id}:cultivar={cultivar_id}:q={normalized_q}"
    )
    return await _cached_query(
        session,
        cache_key=cache_key,
        sql="""
            SELECT
                stack.id,
                stack.code,
                stack.owner_company_id,
                stack.names_i18n,
                stack.descriptions_i18n,
                stack.stewardship_summary_i18n,
                stack.catalog_version,
                COALESCE(trait_data.traits, '[]'::JSONB) AS traits,
                COALESCE(event_data.events, '[]'::JSONB) AS events
            FROM catalog.current_technology_stacks AS stack
            LEFT JOIN LATERAL (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'trait_id', trait.id,
                        'code', trait.code,
                        'category', trait.category,
                        'names_i18n', trait.names_i18n,
                        'is_primary', link.is_primary
                    )
                    ORDER BY link.is_primary DESC, trait.code
                ) AS traits
                FROM catalog.technology_stack_traits AS link
                JOIN catalog.current_biotech_traits AS trait
                  ON trait.id = link.trait_id
                WHERE link.technology_stack_id = stack.id
            ) AS trait_data ON TRUE
            LEFT JOIN LATERAL (
                SELECT jsonb_agg(
                    jsonb_build_object(
                        'event_id', event.id,
                        'event_code', event.event_code,
                        'event_type', event.event_type,
                        'names_i18n', event.names_i18n
                    )
                    ORDER BY event.event_code
                ) AS events
                FROM catalog.technology_stack_events AS link
                JOIN catalog.current_biotech_events AS event
                  ON event.id = link.event_id
                WHERE link.technology_stack_id = stack.id
            ) AS event_data ON TRUE
            WHERE (
                CAST(:crop_id AS UUID) IS NULL
                OR EXISTS (
                    SELECT 1
                    FROM catalog.cultivar_technology_stacks AS crop_stack
                    JOIN catalog.cultivars AS crop_cultivar
                      ON crop_cultivar.id = crop_stack.cultivar_id
                    WHERE crop_cultivar.crop_id = CAST(:crop_id AS UUID)
                      AND crop_stack.technology_stack_id = stack.id
                      AND crop_stack.verification_status IN (
                          'APPROVED', 'PUBLISHED'
                      )
                )
            )
              AND (
                  CAST(:cultivar_id AS UUID) IS NULL
                  OR EXISTS (
                      SELECT 1
                      FROM catalog.cultivar_technology_stacks AS cultivar_stack
                      WHERE cultivar_stack.cultivar_id = CAST(:cultivar_id AS UUID)
                        AND cultivar_stack.technology_stack_id = stack.id
                        AND cultivar_stack.verification_status IN (
                            'APPROVED', 'PUBLISHED'
                        )
                  )
              )
              AND (
                  :query = ''
                  OR lower(stack.code) LIKE '%' || :query || '%'
                  OR lower(COALESCE(stack.names_i18n ->> 'pt-BR', ''))
                     LIKE '%' || :query || '%'
              )
            ORDER BY stack.code
        """,
        parameters={
            "crop_id": crop_id,
            "cultivar_id": cultivar_id,
            "query": normalized_q,
        },
    )


@router.get("/biological-targets")
async def list_biological_targets(
    session: TenantSessionDep,
    crop_id: UUID | None = Query(default=None),
    category: str | None = Query(default=None, max_length=50),
    q: str | None = Query(default=None, max_length=100),
    limit: int = Query(default=100, ge=1, le=500),
    offset: int = Query(default=0, ge=0),
) -> list[dict[str, Any]]:
    normalized_q = (q or "").strip().lower()
    normalized_category = category.upper() if category else None
    cache_key = (
        "catalog:targets:"
        f"crop={crop_id}:category={normalized_category}:q={normalized_q}:"
        f"limit={limit}:offset={offset}"
    )
    return await _cached_query(
        session,
        cache_key=cache_key,
        sql="""
            SELECT
                target.id,
                target.category,
                target.scientific_name,
                target.canonical_code,
                target.parent_target_id,
                target.common_names_i18n,
                target.descriptions_i18n,
                target.identification_i18n,
                target.symptoms_i18n,
                target.damage_i18n,
                target.lifecycle_i18n,
                target.taxonomy_metadata,
                target.catalog_version
            FROM agronomy.current_biological_targets AS target
            WHERE (
                CAST(:category AS TEXT) IS NULL
                OR target.category::TEXT = CAST(:category AS TEXT)
            )
              AND (
                  CAST(:crop_id AS UUID) IS NULL
                  OR EXISTS (
                      SELECT 1
                      FROM agronomy.target_crop_relations AS relation
                      WHERE relation.biological_target_id = target.id
                        AND relation.crop_id = CAST(:crop_id AS UUID)
                        AND relation.valid_from <= CURRENT_DATE
                        AND (
                            relation.valid_until IS NULL
                            OR relation.valid_until >= CURRENT_DATE
                        )
                  )
              )
              AND (
                  :query = ''
                  OR lower(COALESCE(target.scientific_name, ''))
                     LIKE '%' || :query || '%'
                  OR lower(target.canonical_code)
                     LIKE '%' || :query || '%'
                  OR lower(COALESCE(target.common_names_i18n ->> 'pt-BR', ''))
                     LIKE '%' || :query || '%'
                  OR lower(COALESCE(target.common_names_i18n ->> 'en', ''))
                     LIKE '%' || :query || '%'
              )
            ORDER BY
                target.category,
                target.common_names_i18n ->> 'pt-BR'
            LIMIT :limit
            OFFSET :offset
        """,
        parameters={
            "crop_id": crop_id,
            "category": normalized_category,
            "query": normalized_q,
            "limit": limit,
            "offset": offset,
        },
    )


@router.get("/crop-stages")
async def list_crop_stages(
    session: TenantSessionDep,
    crop_id: UUID,
) -> list[dict[str, Any]]:
    return await _cached_query(
        session,
        cache_key=f"catalog:crop-stages:crop={crop_id}",
        sql="""
            SELECT
                id,
                crop_id,
                code,
                display_order,
                names_i18n,
                descriptions_i18n,
                dae_start,
                dae_end,
                catalog_version
            FROM agronomy.current_crop_stages
            WHERE crop_id = :crop_id
            ORDER BY display_order
        """,
        parameters={"crop_id": crop_id},
    )


@router.get("/sampling-methods")
async def list_sampling_methods(
    session: TenantSessionDep,
) -> list[dict[str, Any]]:
    return await _cached_query(
        session,
        cache_key="catalog:sampling-methods:current",
        sql="""
            SELECT
                id,
                code,
                names_i18n,
                instructions_i18n,
                default_sample_size,
                equipment_i18n,
                catalog_version
            FROM agronomy.current_sampling_methods
            ORDER BY code
        """,
        parameters={},
    )


@router.get("/monitoring-metrics")
async def list_monitoring_metrics(
    session: TenantSessionDep,
) -> list[dict[str, Any]]:
    return await _cached_query(
        session,
        cache_key="catalog:monitoring-metrics:active",
        sql="""
            SELECT
                id,
                code,
                value_type,
                unit_code,
                decimal_places,
                minimum_value,
                maximum_value,
                names_i18n,
                descriptions_i18n
            FROM agronomy.monitoring_metrics
            WHERE is_active
            ORDER BY code
        """,
        parameters={},
    )


@router.get("/active-ingredients")
async def list_active_ingredients(
    session: TenantSessionDep,
    q: str | None = Query(default=None, max_length=100),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
) -> list[dict[str, Any]]:
    normalized_q = (q or "").strip().lower()
    cache_key = (
        "catalog:active-ingredients:"
        f"q={normalized_q}:limit={limit}:offset={offset}"
    )
    return await _cached_query(
        session,
        cache_key=cache_key,
        sql="""
            SELECT
                id,
                canonical_name,
                cas_number,
                ingredient_kind,
                display_names_i18n,
                descriptions_i18n,
                chemical_group_i18n,
                catalog_version
            FROM catalog.current_active_ingredients
            WHERE (
                :query = ''
                OR lower(canonical_name) LIKE '%' || :query || '%'
                OR lower(COALESCE(display_names_i18n ->> 'pt-BR', ''))
                   LIKE '%' || :query || '%'
                OR lower(COALESCE(display_names_i18n ->> 'en', ''))
                   LIKE '%' || :query || '%'
            )
            ORDER BY canonical_name
            LIMIT :limit
            OFFSET :offset
        """,
        parameters={
            "query": normalized_q,
            "limit": limit,
            "offset": offset,
        },
    )
