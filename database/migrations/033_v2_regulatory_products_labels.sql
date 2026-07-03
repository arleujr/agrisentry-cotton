-- AgriSentry - Cotton
-- V2 Part 4A.2 / Migration 033
-- Internal regulatory layer: registered products, formulations, labels
-- and registered use patterns.
--
-- Requires V2 Parts 2, 3 and 4A.1.

BEGIN;

DO $types$
BEGIN
    IF to_regtype('catalog.product_registration_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.product_registration_status AS ENUM (
                'ACTIVE',
                'SUSPENDED',
                'CANCELED',
                'EXPIRED',
                'PENDING',
                'UNKNOWN'
            )
        $ddl$;
    END IF;

    IF to_regtype('catalog.label_scope') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.label_scope AS ENUM (
                'COMMERCIAL_PRODUCT',
                'BIOLOGICAL_PRODUCT',
                'ADJUVANT',
                'OTHER'
            )
        $ddl$;
    END IF;
END;
$types$;

CREATE TABLE catalog.registered_products (
    id                              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    registration_owner_company_id   UUID,
    canonical_product_name          VARCHAR(255) NOT NULL,
    label_scope                     catalog.label_scope NOT NULL
                                    DEFAULT 'COMMERCIAL_PRODUCT',
    is_active                       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at                      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_registered_products_owner
        FOREIGN KEY (registration_owner_company_id)
        REFERENCES catalog.companies (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_registered_products_name
        CHECK (btrim(canonical_product_name) <> '')
);

CREATE UNIQUE INDEX uq_registered_products_name_owner
    ON catalog.registered_products (
        lower(canonical_product_name),
        COALESCE(
            registration_owner_company_id,
            '00000000-0000-0000-0000-000000000000'::UUID
        )
    );

CREATE TABLE catalog.product_registrations (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    registered_product_id   UUID NOT NULL,
    jurisdiction_code       VARCHAR(32) NOT NULL,
    authority_code          VARCHAR(100) NOT NULL,
    registration_number     VARCHAR(150) NOT NULL,
    status                  catalog.product_registration_status
                            NOT NULL DEFAULT 'UNKNOWN',
    registered_at           DATE,
    expires_at              DATE,
    source_document_id      UUID,
    verified_at             TIMESTAMPTZ,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_product_registrations_product
        FOREIGN KEY (registered_product_id)
        REFERENCES catalog.registered_products (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_product_registrations_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_product_registrations_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_product_registrations_authority
        CHECK (btrim(authority_code) <> ''),
    CONSTRAINT ck_product_registrations_number
        CHECK (btrim(registration_number) <> ''),
    CONSTRAINT ck_product_registrations_dates
        CHECK (
            expires_at IS NULL
            OR registered_at IS NULL
            OR expires_at >= registered_at
        ),
    CONSTRAINT uq_product_registrations_number
        UNIQUE (
            jurisdiction_code,
            authority_code,
            registration_number
        )
);

CREATE TABLE catalog.product_formulations (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    registered_product_id   UUID NOT NULL,
    formulation_code        VARCHAR(50),
    formulation_i18n        JSONB,
    concentration_summary   JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_product_formulations_product
        FOREIGN KEY (registered_product_id)
        REFERENCES catalog.registered_products (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_product_formulations_code
        CHECK (
            formulation_code IS NULL
            OR btrim(formulation_code) <> ''
        ),
    CONSTRAINT ck_product_formulations_i18n
        CHECK (
            formulation_i18n IS NULL
            OR shared.is_valid_i18n_text(formulation_i18n)
        ),
    CONSTRAINT ck_product_formulations_concentration
        CHECK (jsonb_typeof(concentration_summary) = 'object')
);

CREATE TABLE catalog.product_active_ingredients (
    product_formulation_id   UUID NOT NULL,
    active_ingredient_id     UUID NOT NULL,
    concentration_value      NUMERIC,
    concentration_unit       VARCHAR(50),
    is_primary               BOOLEAN NOT NULL DEFAULT TRUE,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_product_active_ingredients
        PRIMARY KEY (
            product_formulation_id,
            active_ingredient_id
        ),
    CONSTRAINT fk_product_active_ingredients_formulation
        FOREIGN KEY (product_formulation_id)
        REFERENCES catalog.product_formulations (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_product_active_ingredients_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES catalog.active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_product_active_ingredients_concentration
        CHECK (
            concentration_value IS NULL
            OR concentration_value > 0
        ),
    CONSTRAINT ck_product_active_ingredients_unit
        CHECK (
            concentration_unit IS NULL
            OR btrim(concentration_unit) <> ''
        )
);

CREATE TABLE catalog.product_biological_agents (
    product_formulation_id   UUID NOT NULL,
    biological_agent_id      UUID NOT NULL,
    concentration_metadata   JSONB NOT NULL DEFAULT '{}'::JSONB,
    is_primary               BOOLEAN NOT NULL DEFAULT TRUE,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_product_biological_agents
        PRIMARY KEY (
            product_formulation_id,
            biological_agent_id
        ),
    CONSTRAINT fk_product_biological_agents_formulation
        FOREIGN KEY (product_formulation_id)
        REFERENCES catalog.product_formulations (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_product_biological_agents_agent
        FOREIGN KEY (biological_agent_id)
        REFERENCES agronomy.biological_control_agents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_product_biological_agents_concentration
        CHECK (jsonb_typeof(concentration_metadata) = 'object')
);

CREATE TABLE catalog.label_versions (
    id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_registration_id  UUID NOT NULL,
    version_code             VARCHAR(100) NOT NULL,
    status                   shared.publication_status NOT NULL DEFAULT 'DRAFT',
    effective_from           TIMESTAMPTZ,
    effective_until          TIMESTAMPTZ,
    source_document_id       UUID NOT NULL,
    content_hash_sha256      VARCHAR(64) NOT NULL,
    created_by               UUID,
    reviewed_by              UUID,
    published_by             UUID,
    reviewed_at              TIMESTAMPTZ,
    published_at             TIMESTAMPTZ,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_label_versions_registration
        FOREIGN KEY (product_registration_id)
        REFERENCES catalog.product_registrations (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_label_versions_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_label_versions_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_label_versions_reviewed_by
        FOREIGN KEY (reviewed_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_label_versions_published_by
        FOREIGN KEY (published_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_label_versions_code
        CHECK (btrim(version_code) <> ''),
    CONSTRAINT ck_label_versions_dates
        CHECK (
            effective_until IS NULL
            OR (
                effective_from IS NOT NULL
                AND effective_until > effective_from
            )
        ),
    CONSTRAINT ck_label_versions_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_label_versions_publication
        CHECK (
            status <> 'PUBLISHED'
            OR (
                reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
                AND published_by IS NOT NULL
                AND published_at IS NOT NULL
            )
        ),
    CONSTRAINT uq_label_versions_code
        UNIQUE (product_registration_id, version_code)
);

CREATE TABLE catalog.registered_use_patterns (
    id                         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    label_version_id           UUID NOT NULL,
    product_formulation_id     UUID NOT NULL,
    crop_id                    UUID NOT NULL,
    biological_target_id       UUID,
    application_mode           catalog.application_mode NOT NULL,
    start_stage_id             UUID,
    end_stage_id               UUID,
    dae_start                  INTEGER,
    dae_end                    INTEGER,
    maximum_applications       SMALLINT,
    minimum_interval_days      SMALLINT,
    preharvest_interval_days   INTEGER,
    dose_metadata              JSONB NOT NULL DEFAULT '{}'::JSONB,
    equipment_requirements_i18n JSONB,
    conditions_i18n            JSONB,
    restrictions_i18n          JSONB,
    status                     shared.publication_status NOT NULL DEFAULT 'DRAFT',
    source_document_id         UUID NOT NULL,
    content_hash_sha256        VARCHAR(64) NOT NULL,
    valid_from                 TIMESTAMPTZ,
    valid_until                TIMESTAMPTZ,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_registered_use_patterns_label
        FOREIGN KEY (label_version_id)
        REFERENCES catalog.label_versions (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_registered_use_patterns_formulation
        FOREIGN KEY (product_formulation_id)
        REFERENCES catalog.product_formulations (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_registered_use_patterns_crop
        FOREIGN KEY (crop_id)
        REFERENCES catalog.crops (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_registered_use_patterns_target
        FOREIGN KEY (biological_target_id)
        REFERENCES agronomy.biological_targets (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_registered_use_patterns_start_stage
        FOREIGN KEY (start_stage_id)
        REFERENCES agronomy.crop_stages (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_registered_use_patterns_end_stage
        FOREIGN KEY (end_stage_id)
        REFERENCES agronomy.crop_stages (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_registered_use_patterns_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_registered_use_patterns_boundary
        CHECK (
            start_stage_id IS NOT NULL
            OR end_stage_id IS NOT NULL
            OR dae_start IS NOT NULL
            OR dae_end IS NOT NULL
        ),
    CONSTRAINT ck_registered_use_patterns_dae
        CHECK (
            (dae_start IS NULL OR dae_start >= 0)
            AND (dae_end IS NULL OR dae_end >= 0)
            AND (
                dae_start IS NULL
                OR dae_end IS NULL
                OR dae_end >= dae_start
            )
        ),
    CONSTRAINT ck_registered_use_patterns_counts
        CHECK (
            (maximum_applications IS NULL OR maximum_applications > 0)
            AND (minimum_interval_days IS NULL OR minimum_interval_days >= 0)
            AND (
                preharvest_interval_days IS NULL
                OR preharvest_interval_days >= 0
            )
        ),
    CONSTRAINT ck_registered_use_patterns_dose
        CHECK (jsonb_typeof(dose_metadata) = 'object'),
    CONSTRAINT ck_registered_use_patterns_equipment
        CHECK (
            equipment_requirements_i18n IS NULL
            OR shared.is_valid_i18n_text(equipment_requirements_i18n)
        ),
    CONSTRAINT ck_registered_use_patterns_conditions
        CHECK (
            conditions_i18n IS NULL
            OR shared.is_valid_i18n_text(conditions_i18n)
        ),
    CONSTRAINT ck_registered_use_patterns_restrictions
        CHECK (
            restrictions_i18n IS NULL
            OR shared.is_valid_i18n_text(restrictions_i18n)
        ),
    CONSTRAINT ck_registered_use_patterns_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_registered_use_patterns_validity
        CHECK (
            valid_until IS NULL
            OR (
                valid_from IS NOT NULL
                AND valid_until > valid_from
            )
        )
);

CREATE INDEX ix_registered_use_patterns_lookup
    ON catalog.registered_use_patterns (
        crop_id,
        biological_target_id,
        application_mode,
        status
    );

CREATE OR REPLACE FUNCTION catalog.assert_use_pattern_label_consistency()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    label_product_id UUID;
    formulation_product_id UUID;
BEGIN
    SELECT registration.registered_product_id
    INTO label_product_id
    FROM catalog.label_versions AS label
    JOIN catalog.product_registrations AS registration
      ON registration.id = label.product_registration_id
    WHERE label.id = NEW.label_version_id;

    SELECT formulation.registered_product_id
    INTO formulation_product_id
    FROM catalog.product_formulations AS formulation
    WHERE formulation.id = NEW.product_formulation_id;

    IF label_product_id IS NULL
       OR formulation_product_id IS NULL
       OR label_product_id <> formulation_product_id
    THEN
        RAISE EXCEPTION
            'Use pattern label and formulation must belong to the same registered product'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_use_patterns_consistency
BEFORE INSERT OR UPDATE OF label_version_id, product_formulation_id
ON catalog.registered_use_patterns
FOR EACH ROW
EXECUTE FUNCTION catalog.assert_use_pattern_label_consistency();

CREATE TRIGGER trg_registered_products_updated_at
BEFORE UPDATE ON catalog.registered_products
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_product_registrations_updated_at
BEFORE UPDATE ON catalog.product_registrations
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_product_formulations_updated_at
BEFORE UPDATE ON catalog.product_formulations
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_label_versions_updated_at
BEFORE UPDATE ON catalog.label_versions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_registered_use_patterns_updated_at
BEFORE UPDATE ON catalog.registered_use_patterns
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_label_versions_immutable
BEFORE UPDATE OR DELETE ON catalog.label_versions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_registered_use_patterns_immutable
BEFORE UPDATE OR DELETE ON catalog.registered_use_patterns
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

GRANT SELECT
    ON catalog.registered_products,
       catalog.product_registrations,
       catalog.product_formulations,
       catalog.product_active_ingredients,
       catalog.product_biological_agents,
       catalog.label_versions,
       catalog.registered_use_patterns
    TO agrisentry_runtime, agrisentry_worker;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON catalog.registered_products,
       catalog.product_registrations,
       catalog.product_formulations,
       catalog.product_active_ingredients,
       catalog.product_biological_agents,
       catalog.label_versions,
       catalog.registered_use_patterns
    TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '033_v2_regulatory_products_labels',
    'Registered products, formulations, labels and registered use patterns'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
