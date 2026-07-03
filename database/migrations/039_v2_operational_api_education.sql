-- AgriSentry - Cotton
-- V2 Part 5A / Migration 039
-- Permanent field registration, educational hub and read models.
-- Requires V2 Parts 2, 3, 4A.1, 4A.2 and 4B.

BEGIN;

CREATE SCHEMA IF NOT EXISTS education AUTHORIZATION agrisentry_admin;

GRANT USAGE ON SCHEMA education
    TO agrisentry_runtime, agrisentry_worker,
       agrisentry_catalog_editor, agrisentry_admin;

DO $types$
BEGIN
    IF to_regtype('tenant.field_registration_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.field_registration_status AS ENUM (
                'DRAFT', 'ACTIVE', 'ARCHIVED'
            )
        $ddl$;
    END IF;

    IF to_regtype('education.media_kind') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE education.media_kind AS ENUM (
                'IMAGE', 'VIDEO', 'DIAGRAM', 'DOCUMENT', 'AUDIO', 'OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('education.article_kind') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE education.article_kind AS ENUM (
                'IDENTIFICATION', 'PHENOLOGY_GUIDE', 'INTEGRATED_MANAGEMENT',
                'MONITORING_GUIDE', 'TECHNOLOGY_STEWARDSHIP',
                'APPLICATION_SAFETY', 'GLOSSARY', 'OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('education.media_role') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE education.media_role AS ENUM (
                'HERO', 'GALLERY', 'IDENTIFICATION', 'SYMPTOM',
                'LIFE_STAGE', 'DIAGRAM', 'DOWNLOAD', 'OTHER'
            )
        $ddl$;
    END IF;
END;
$types$;

-- V1 required emergence at field level. V2 moves emergence to the crop cycle,
-- allowing a permanent field to be registered before planting.
ALTER TABLE mipd.fields
    ALTER COLUMN emergence_at DROP NOT NULL;

ALTER TABLE mipd.fields
    ADD COLUMN IF NOT EXISTS registration_status
        tenant.field_registration_status NOT NULL DEFAULT 'ACTIVE',
    ADD COLUMN IF NOT EXISTS description_i18n JSONB,
    ADD COLUMN IF NOT EXISTS metadata JSONB NOT NULL DEFAULT '{}'::JSONB;

ALTER TABLE mipd.fields
    ADD CONSTRAINT ck_fields_description_i18n_v2
        CHECK (
            description_i18n IS NULL
            OR shared.is_valid_i18n_text(description_i18n)
        ),
    ADD CONSTRAINT ck_fields_metadata_v2
        CHECK (jsonb_typeof(metadata) = 'object');

CREATE INDEX ix_fields_registration_status_v2
    ON mipd.fields (organization_id, registration_status, name)
    WHERE is_active;

CREATE TABLE education.media_assets (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    media_kind           education.media_kind NOT NULL,
    storage_url          TEXT NOT NULL,
    thumbnail_url        TEXT,
    mime_type            VARCHAR(100),
    alt_text_i18n        JSONB NOT NULL,
    captions_i18n        JSONB,
    attribution_i18n     JSONB,
    license_code         VARCHAR(100),
    source_document_id   UUID,
    width_pixels         INTEGER,
    height_pixels        INTEGER,
    duration_seconds     NUMERIC(12,3),
    metadata             JSONB NOT NULL DEFAULT '{}'::JSONB,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_media_assets_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_media_assets_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_media_assets_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_media_assets_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_media_assets_storage_url
        CHECK (storage_url ~ '^https?://'),
    CONSTRAINT ck_media_assets_thumbnail_url
        CHECK (thumbnail_url IS NULL OR thumbnail_url ~ '^https?://'),
    CONSTRAINT ck_media_assets_alt
        CHECK (shared.is_valid_i18n_text(alt_text_i18n)),
    CONSTRAINT ck_media_assets_captions
        CHECK (
            captions_i18n IS NULL
            OR shared.is_valid_i18n_text(captions_i18n)
        ),
    CONSTRAINT ck_media_assets_attribution
        CHECK (
            attribution_i18n IS NULL
            OR shared.is_valid_i18n_text(attribution_i18n)
        ),
    CONSTRAINT ck_media_assets_dimensions
        CHECK (
            (width_pixels IS NULL OR width_pixels > 0)
            AND (height_pixels IS NULL OR height_pixels > 0)
            AND (duration_seconds IS NULL OR duration_seconds >= 0)
        ),
    CONSTRAINT ck_media_assets_metadata
        CHECK (jsonb_typeof(metadata) = 'object'),
    CONSTRAINT ck_media_assets_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_media_assets_publication
        CHECK (
            status <> 'PUBLISHED'
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
                AND published_by IS NOT NULL
                AND published_at IS NOT NULL
            )
        )
);

CREATE TABLE education.knowledge_articles (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug                 VARCHAR(180) NOT NULL UNIQUE,
    article_kind         education.article_kind NOT NULL,
    crop_id              UUID,
    biological_target_id UUID,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_knowledge_articles_crop
        FOREIGN KEY (crop_id) REFERENCES catalog.crops (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_knowledge_articles_target
        FOREIGN KEY (biological_target_id)
        REFERENCES agronomy.biological_targets (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_knowledge_articles_slug
        CHECK (slug ~ '^[a-z0-9][a-z0-9-]*$')
);

CREATE TABLE education.knowledge_article_revisions (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    article_id           UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    catalog_release_id   UUID,
    status               shared.publication_status NOT NULL DEFAULT 'DRAFT',
    title_i18n           JSONB NOT NULL,
    summary_i18n         JSONB,
    body_markdown_i18n   JSONB NOT NULL,
    key_points           JSONB NOT NULL DEFAULT '[]'::JSONB,
    source_document_id   UUID,
    valid_from           TIMESTAMPTZ,
    valid_until          TIMESTAMPTZ,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    created_by           UUID,
    reviewed_by          UUID,
    published_by         UUID,
    reviewed_at          TIMESTAMPTZ,
    published_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_article_revisions_article
        FOREIGN KEY (article_id)
        REFERENCES education.knowledge_articles (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_article_revisions_release
        FOREIGN KEY (catalog_release_id)
        REFERENCES catalog.catalog_releases (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_article_revisions_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_article_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_article_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_article_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_article_revisions_number
        CHECK (revision_number > 0),
    CONSTRAINT ck_article_revisions_title
        CHECK (shared.is_valid_i18n_text(title_i18n)),
    CONSTRAINT ck_article_revisions_summary
        CHECK (
            summary_i18n IS NULL
            OR shared.is_valid_i18n_text(summary_i18n)
        ),
    CONSTRAINT ck_article_revisions_body
        CHECK (shared.is_valid_i18n_text(body_markdown_i18n)),
    CONSTRAINT ck_article_revisions_key_points
        CHECK (jsonb_typeof(key_points) = 'array'),
    CONSTRAINT ck_article_revisions_validity
        CHECK (
            valid_until IS NULL
            OR (valid_from IS NOT NULL AND valid_until > valid_from)
        ),
    CONSTRAINT ck_article_revisions_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_article_revisions_publication
        CHECK (
            status <> 'PUBLISHED'
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
                AND published_by IS NOT NULL
                AND published_at IS NOT NULL
            )
        ),
    CONSTRAINT uq_article_revisions_number
        UNIQUE (article_id, revision_number),
    CONSTRAINT uq_article_revisions_release
        UNIQUE (catalog_release_id, article_id)
);

CREATE TABLE education.article_crop_stages (
    article_id     UUID NOT NULL,
    crop_stage_id  UUID NOT NULL,
    display_order  SMALLINT NOT NULL DEFAULT 1,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_article_crop_stages
        PRIMARY KEY (article_id, crop_stage_id),
    CONSTRAINT fk_article_crop_stages_article
        FOREIGN KEY (article_id)
        REFERENCES education.knowledge_articles (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_article_crop_stages_stage
        FOREIGN KEY (crop_stage_id)
        REFERENCES agronomy.crop_stages (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_article_crop_stages_order
        CHECK (display_order > 0)
);

CREATE TABLE education.article_media (
    article_revision_id UUID NOT NULL,
    media_asset_id      UUID NOT NULL,
    media_role          education.media_role NOT NULL,
    display_order       SMALLINT NOT NULL DEFAULT 1,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_article_media
        PRIMARY KEY (article_revision_id, media_asset_id),
    CONSTRAINT fk_article_media_revision
        FOREIGN KEY (article_revision_id)
        REFERENCES education.knowledge_article_revisions (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_article_media_asset
        FOREIGN KEY (media_asset_id)
        REFERENCES education.media_assets (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_article_media_order
        CHECK (display_order > 0)
);

CREATE TABLE education.target_media (
    biological_target_id UUID NOT NULL,
    media_asset_id       UUID NOT NULL,
    media_role           education.media_role NOT NULL,
    life_stage_code      VARCHAR(100),
    display_order        SMALLINT NOT NULL DEFAULT 1,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_target_media
        PRIMARY KEY (biological_target_id, media_asset_id),
    CONSTRAINT fk_target_media_target
        FOREIGN KEY (biological_target_id)
        REFERENCES agronomy.biological_targets (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_target_media_asset
        FOREIGN KEY (media_asset_id)
        REFERENCES education.media_assets (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_target_media_life_stage
        CHECK (
            life_stage_code IS NULL
            OR btrim(life_stage_code) <> ''
        ),
    CONSTRAINT ck_target_media_order
        CHECK (display_order > 0)
);

CREATE TABLE education.stage_target_cards (
    id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_id                  UUID NOT NULL,
    crop_stage_id            UUID NOT NULL,
    biological_target_id     UUID NOT NULL,
    target_window_type       agronomy.target_window_type NOT NULL
                             DEFAULT 'EDUCATIONAL',
    prominence_rank          SMALLINT NOT NULL DEFAULT 50,
    headline_i18n            JSONB,
    guidance_i18n            JSONB,
    knowledge_article_id     UUID,
    hero_media_asset_id      UUID,
    catalog_release_id       UUID,
    source_document_id       UUID,
    status                   shared.publication_status NOT NULL DEFAULT 'DRAFT',
    valid_from               TIMESTAMPTZ,
    valid_until              TIMESTAMPTZ,
    content_hash_sha256      VARCHAR(64) NOT NULL,
    created_by               UUID,
    reviewed_by              UUID,
    published_by             UUID,
    reviewed_at              TIMESTAMPTZ,
    published_at             TIMESTAMPTZ,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_stage_target_cards_crop
        FOREIGN KEY (crop_id) REFERENCES catalog.crops (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stage_target_cards_stage
        FOREIGN KEY (crop_stage_id) REFERENCES agronomy.crop_stages (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stage_target_cards_target
        FOREIGN KEY (biological_target_id)
        REFERENCES agronomy.biological_targets (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stage_target_cards_article
        FOREIGN KEY (knowledge_article_id)
        REFERENCES education.knowledge_articles (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stage_target_cards_media
        FOREIGN KEY (hero_media_asset_id)
        REFERENCES education.media_assets (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stage_target_cards_release
        FOREIGN KEY (catalog_release_id)
        REFERENCES catalog.catalog_releases (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stage_target_cards_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stage_target_cards_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stage_target_cards_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stage_target_cards_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stage_target_cards_rank
        CHECK (prominence_rank BETWEEN 1 AND 100),
    CONSTRAINT ck_stage_target_cards_headline
        CHECK (
            headline_i18n IS NULL
            OR shared.is_valid_i18n_text(headline_i18n)
        ),
    CONSTRAINT ck_stage_target_cards_guidance
        CHECK (
            guidance_i18n IS NULL
            OR shared.is_valid_i18n_text(guidance_i18n)
        ),
    CONSTRAINT ck_stage_target_cards_validity
        CHECK (
            valid_until IS NULL
            OR (valid_from IS NOT NULL AND valid_until > valid_from)
        ),
    CONSTRAINT ck_stage_target_cards_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_stage_target_cards_publication
        CHECK (
            status <> 'PUBLISHED'
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
                AND published_by IS NOT NULL
                AND published_at IS NOT NULL
            )
        ),
    CONSTRAINT uq_stage_target_cards_scope
        UNIQUE (
            crop_id,
            crop_stage_id,
            biological_target_id,
            target_window_type,
            catalog_release_id
        )
);

CREATE INDEX ix_stage_target_cards_lookup
    ON education.stage_target_cards (
        crop_id,
        crop_stage_id,
        status,
        prominence_rank DESC
    );

CREATE INDEX ix_target_media_lookup
    ON education.target_media (
        biological_target_id,
        media_role,
        display_order
    );

CREATE TRIGGER trg_media_assets_updated_at
BEFORE UPDATE ON education.media_assets
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_knowledge_articles_updated_at
BEFORE UPDATE ON education.knowledge_articles
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_article_revisions_updated_at
BEFORE UPDATE ON education.knowledge_article_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_stage_target_cards_updated_at
BEFORE UPDATE ON education.stage_target_cards
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_media_assets_immutable
BEFORE UPDATE OR DELETE ON education.media_assets
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_article_revisions_immutable
BEFORE UPDATE OR DELETE ON education.knowledge_article_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_stage_target_cards_immutable
BEFORE UPDATE OR DELETE ON education.stage_target_cards
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE VIEW education.current_articles
WITH (security_barrier = TRUE)
AS
SELECT
    article.id,
    article.slug,
    article.article_kind,
    article.crop_id,
    article.biological_target_id,
    revision.id AS revision_id,
    revision.title_i18n,
    revision.summary_i18n,
    revision.body_markdown_i18n,
    revision.key_points,
    release.version AS catalog_version
FROM education.knowledge_articles AS article
JOIN education.knowledge_article_revisions AS revision
  ON revision.article_id = article.id
JOIN catalog.published_catalogs AS pointer
  ON pointer.release_id = revision.catalog_release_id
JOIN catalog.catalog_releases AS release
  ON release.id = pointer.release_id
WHERE article.is_active
  AND revision.status = 'PUBLISHED'
  AND (revision.valid_from IS NULL OR revision.valid_from <= CURRENT_TIMESTAMP)
  AND (revision.valid_until IS NULL OR revision.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW education.current_media_assets
WITH (security_barrier = TRUE)
AS
SELECT
    id,
    media_kind,
    storage_url,
    thumbnail_url,
    mime_type,
    alt_text_i18n,
    captions_i18n,
    attribution_i18n,
    license_code,
    width_pixels,
    height_pixels,
    duration_seconds,
    metadata
FROM education.media_assets
WHERE status = 'PUBLISHED';

CREATE VIEW education.stage_guide_view
WITH (security_barrier = TRUE)
AS
SELECT
    card.id AS card_id,
    card.crop_id,
    card.crop_stage_id,
    stage.code AS stage_code,
    stage.display_order AS stage_display_order,
    stage.names_i18n AS stage_names_i18n,
    stage.descriptions_i18n AS stage_descriptions_i18n,
    stage.dae_start,
    stage.dae_end,
    card.biological_target_id,
    target.category AS target_category,
    target.scientific_name,
    target.canonical_code,
    target.common_names_i18n,
    target.identification_i18n,
    target.symptoms_i18n,
    target.damage_i18n,
    card.target_window_type,
    card.prominence_rank,
    card.headline_i18n,
    card.guidance_i18n,
    card.knowledge_article_id,
    article.slug AS article_slug,
    card.hero_media_asset_id,
    media.storage_url AS hero_media_url,
    media.thumbnail_url AS hero_thumbnail_url,
    media.alt_text_i18n AS hero_alt_text_i18n
FROM education.stage_target_cards AS card
JOIN agronomy.current_crop_stages AS stage
  ON stage.id = card.crop_stage_id
JOIN agronomy.current_biological_targets AS target
  ON target.id = card.biological_target_id
LEFT JOIN education.knowledge_articles AS article
  ON article.id = card.knowledge_article_id
LEFT JOIN education.current_media_assets AS media
  ON media.id = card.hero_media_asset_id
JOIN catalog.published_catalogs AS pointer
  ON pointer.release_id = card.catalog_release_id
WHERE card.status = 'PUBLISHED'
  AND (card.valid_from IS NULL OR card.valid_from <= CURRENT_TIMESTAMP)
  AND (card.valid_until IS NULL OR card.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW tenant.field_registry_view
WITH (security_barrier = TRUE)
AS
SELECT
    field.organization_id,
    field.id,
    field.name,
    field.external_code,
    field.jurisdiction_code,
    field.timezone,
    field.registration_status,
    field.description_i18n,
    field.metadata,
    field.area_hectares AS declared_area_ha,
    boundary.calculated_area_ha,
    boundary.id AS boundary_id,
    CASE
        WHEN boundary.geometry IS NULL THEN NULL
        ELSE ST_AsGeoJSON(boundary.geometry)::JSONB
    END AS boundary_geojson,
    cycle.id AS current_crop_cycle_id,
    cycle.crop_id AS current_crop_id,
    cycle.cultivar_id AS current_cultivar_id,
    cycle.technology_stack_id AS current_technology_stack_id,
    cycle.season_code AS current_season_code,
    cycle.status AS current_cycle_status,
    field.created_at,
    field.updated_at
FROM mipd.fields AS field
LEFT JOIN LATERAL (
    SELECT
        current_boundary.id,
        current_boundary.geometry,
        current_boundary.calculated_area_ha
    FROM spatial.field_boundaries AS current_boundary
    WHERE current_boundary.organization_id = field.organization_id
      AND current_boundary.field_id = field.id
      AND current_boundary.valid_until IS NULL
    ORDER BY current_boundary.valid_from DESC
    LIMIT 1
) AS boundary ON TRUE
LEFT JOIN LATERAL (
    SELECT current_cycle.*
    FROM tenant.field_crop_cycles AS current_cycle
    WHERE current_cycle.organization_id = field.organization_id
      AND current_cycle.field_id = field.id
      AND current_cycle.status IN ('PLANNED', 'ACTIVE')
    ORDER BY
        CASE current_cycle.status
            WHEN 'ACTIVE' THEN 1
            WHEN 'PLANNED' THEN 2
            ELSE 3
        END,
        current_cycle.created_at DESC
    LIMIT 1
) AS cycle ON TRUE
WHERE field.is_active
  AND shared.tenant_matches(field.organization_id);

GRANT SELECT
    ON education.media_assets,
       education.knowledge_articles,
       education.knowledge_article_revisions,
       education.article_crop_stages,
       education.article_media,
       education.target_media,
       education.stage_target_cards,
       education.current_articles,
       education.current_media_assets,
       education.stage_guide_view
    TO agrisentry_runtime, agrisentry_worker;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON education.media_assets,
       education.knowledge_articles,
       education.knowledge_article_revisions,
       education.article_crop_stages,
       education.article_media,
       education.target_media,
       education.stage_target_cards
    TO agrisentry_catalog_editor, agrisentry_admin;

GRANT SELECT ON tenant.field_registry_view
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

GRANT USAGE ON SCHEMA mipd
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

GRANT SELECT, INSERT, UPDATE
    ON mipd.fields
    TO agrisentry_runtime;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON mipd.fields
    TO agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '039_v2_operational_api_education',
    'Permanent field registration, educational hub and read models'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
