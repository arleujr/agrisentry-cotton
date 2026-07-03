-- AgriSentry - Cotton
-- V2 Part 4A.2 / Migration 034
-- Mixture restrictions, residual/carryover rules and tenant application history

BEGIN;

DO $types$
BEGIN
    IF to_regtype('catalog.mixture_rule_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.mixture_rule_type AS ENUM (
                'PHYSICAL_INCOMPATIBILITY',
                'CHEMICAL_INCOMPATIBILITY',
                'BIOLOGICAL_ANTAGONISM',
                'CROP_INJURY_RISK',
                'TRAIT_RESTRICTION',
                'LABEL_RESTRICTION',
                'BIOLOGICAL_AGENT_INCOMPATIBILITY',
                'OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('catalog.mixture_effect') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.mixture_effect AS ENUM (
                'PROHIBITED',
                'NOT_RECOMMENDED',
                'CONDITIONAL',
                'COMPATIBLE',
                'UNKNOWN'
            )
        $ddl$;
    END IF;

    IF to_regtype('catalog.mixture_component_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.mixture_component_type AS ENUM (
                'ACTIVE_INGREDIENT',
                'BIOLOGICAL_AGENT',
                'ADJUVANT',
                'FERTILIZER',
                'WATER_CONDITIONER',
                'OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('catalog.mixture_component_role') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.mixture_component_role AS ENUM (
                'REQUIRED',
                'TRIGGER',
                'OPTIONAL',
                'PROHIBITED_WITH'
            )
        $ddl$;
    END IF;

    IF to_regtype('tenant.application_record_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.application_record_status AS ENUM (
                'PLANNED',
                'IN_PROGRESS',
                'COMPLETED',
                'CANCELED',
                'FAILED'
            )
        $ddl$;
    END IF;
END;
$types$;

CREATE TABLE catalog.mixture_rules (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    rule_type             catalog.mixture_rule_type NOT NULL,
    effect                catalog.mixture_effect NOT NULL,
    severity_rank         SMALLINT NOT NULL DEFAULT 50,
    crop_id               UUID,
    cultivar_id           UUID,
    technology_stack_id   UUID,
    crop_stage_id         UUID,
    application_mode      catalog.application_mode,
    jurisdiction_code     VARCHAR(32),
    rationale_i18n        JSONB NOT NULL,
    mitigation_i18n       JSONB,
    source_document_id    UUID NOT NULL,
    status                shared.publication_status NOT NULL DEFAULT 'DRAFT',
    valid_from            TIMESTAMPTZ,
    valid_until           TIMESTAMPTZ,
    content_hash_sha256   VARCHAR(64) NOT NULL,
    created_by            UUID,
    reviewed_by           UUID,
    published_by          UUID,
    reviewed_at           TIMESTAMPTZ,
    published_at          TIMESTAMPTZ,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_mixture_rules_crop
        FOREIGN KEY (crop_id)
        REFERENCES catalog.crops (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rules_cultivar
        FOREIGN KEY (cultivar_id)
        REFERENCES catalog.cultivars (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rules_stack
        FOREIGN KEY (technology_stack_id)
        REFERENCES catalog.technology_stacks (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rules_stage
        FOREIGN KEY (crop_stage_id)
        REFERENCES agronomy.crop_stages (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rules_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rules_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rules_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_mixture_rules_reviewed_by
        FOREIGN KEY (reviewed_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_mixture_rules_published_by
        FOREIGN KEY (published_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_mixture_rules_severity
        CHECK (severity_rank BETWEEN 1 AND 100),
    CONSTRAINT ck_mixture_rules_rationale
        CHECK (shared.is_valid_i18n_text(rationale_i18n)),
    CONSTRAINT ck_mixture_rules_mitigation
        CHECK (
            mitigation_i18n IS NULL
            OR shared.is_valid_i18n_text(mitigation_i18n)
        ),
    CONSTRAINT ck_mixture_rules_validity
        CHECK (
            valid_until IS NULL
            OR (
                valid_from IS NOT NULL
                AND valid_until > valid_from
            )
        ),
    CONSTRAINT ck_mixture_rules_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_mixture_rules_publication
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

CREATE TABLE catalog.mixture_rule_components (
    mixture_rule_id          UUID NOT NULL,
    sequence_no              SMALLINT NOT NULL,
    component_type           catalog.mixture_component_type NOT NULL,
    component_role           catalog.mixture_component_role NOT NULL,
    active_ingredient_id     UUID,
    biological_agent_id      UUID,
    external_component_code  VARCHAR(150),
    notes_i18n               JSONB,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_mixture_rule_components
        PRIMARY KEY (mixture_rule_id, sequence_no),
    CONSTRAINT fk_mixture_rule_components_rule
        FOREIGN KEY (mixture_rule_id)
        REFERENCES catalog.mixture_rules (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_mixture_rule_components_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES catalog.active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_mixture_rule_components_agent
        FOREIGN KEY (biological_agent_id)
        REFERENCES agronomy.biological_control_agents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_mixture_rule_components_sequence
        CHECK (sequence_no > 0),
    CONSTRAINT ck_mixture_rule_components_reference
        CHECK (
            num_nonnulls(
                active_ingredient_id,
                biological_agent_id,
                external_component_code
            ) = 1
        ),
    CONSTRAINT ck_mixture_rule_components_kind
        CHECK (
            (
                component_type = 'ACTIVE_INGREDIENT'
                AND active_ingredient_id IS NOT NULL
            )
            OR (
                component_type = 'BIOLOGICAL_AGENT'
                AND biological_agent_id IS NOT NULL
            )
            OR (
                component_type NOT IN (
                    'ACTIVE_INGREDIENT',
                    'BIOLOGICAL_AGENT'
                )
                AND external_component_code IS NOT NULL
            )
        ),
    CONSTRAINT ck_mixture_rule_components_notes
        CHECK (
            notes_i18n IS NULL
            OR shared.is_valid_i18n_text(notes_i18n)
        )
);

CREATE INDEX ix_mixture_components_ingredient
    ON catalog.mixture_rule_components (active_ingredient_id)
    WHERE active_ingredient_id IS NOT NULL;

CREATE TABLE catalog.residual_effect_rules (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    active_ingredient_id  UUID NOT NULL,
    source_crop_id        UUID,
    next_crop_id          UUID NOT NULL,
    jurisdiction_code     VARCHAR(32),
    minimum_interval_days INTEGER NOT NULL,
    soil_conditions       JSONB NOT NULL DEFAULT '{}'::JSONB,
    climate_conditions    JSONB NOT NULL DEFAULT '{}'::JSONB,
    conditions_i18n       JSONB,
    warning_i18n          JSONB NOT NULL,
    source_document_id    UUID NOT NULL,
    status                shared.publication_status NOT NULL DEFAULT 'DRAFT',
    valid_from            TIMESTAMPTZ,
    valid_until           TIMESTAMPTZ,
    content_hash_sha256   VARCHAR(64) NOT NULL,
    created_by            UUID,
    reviewed_by           UUID,
    published_by          UUID,
    reviewed_at           TIMESTAMPTZ,
    published_at          TIMESTAMPTZ,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_residual_rules_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES catalog.active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_residual_rules_source_crop
        FOREIGN KEY (source_crop_id)
        REFERENCES catalog.crops (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_residual_rules_next_crop
        FOREIGN KEY (next_crop_id)
        REFERENCES catalog.crops (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_residual_rules_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_residual_rules_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_residual_rules_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_residual_rules_reviewed_by
        FOREIGN KEY (reviewed_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_residual_rules_published_by
        FOREIGN KEY (published_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_residual_rules_interval
        CHECK (minimum_interval_days >= 0),
    CONSTRAINT ck_residual_rules_json
        CHECK (
            jsonb_typeof(soil_conditions) = 'object'
            AND jsonb_typeof(climate_conditions) = 'object'
        ),
    CONSTRAINT ck_residual_rules_conditions
        CHECK (
            conditions_i18n IS NULL
            OR shared.is_valid_i18n_text(conditions_i18n)
        ),
    CONSTRAINT ck_residual_rules_warning
        CHECK (shared.is_valid_i18n_text(warning_i18n)),
    CONSTRAINT ck_residual_rules_validity
        CHECK (
            valid_until IS NULL
            OR (
                valid_from IS NOT NULL
                AND valid_until > valid_from
            )
        ),
    CONSTRAINT ck_residual_rules_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_residual_rules_publication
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

CREATE INDEX ix_residual_rules_lookup
    ON catalog.residual_effect_rules (
        active_ingredient_id,
        source_crop_id,
        next_crop_id,
        status
    );

CREATE TABLE tenant.field_applications (
    organization_id      UUID NOT NULL,
    id                   UUID NOT NULL DEFAULT gen_random_uuid(),
    crop_cycle_id        UUID NOT NULL,
    assessment_id        UUID,
    status               tenant.application_record_status
                         NOT NULL DEFAULT 'PLANNED',
    application_mode     catalog.application_mode NOT NULL,
    planned_at           TIMESTAMPTZ,
    applied_at           TIMESTAMPTZ,
    treated_area_ha      NUMERIC(14,6),
    weather_snapshot     JSONB,
    equipment_snapshot   JSONB,
    notes_i18n           JSONB,
    created_by           UUID,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_field_applications
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_field_applications_cycle
        FOREIGN KEY (organization_id, crop_cycle_id)
        REFERENCES tenant.field_crop_cycles (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_field_applications_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_field_applications_time
        CHECK (
            applied_at IS NULL
            OR planned_at IS NULL
            OR applied_at >= planned_at - INTERVAL '7 days'
        ),
    CONSTRAINT ck_field_applications_completed
        CHECK (
            status <> 'COMPLETED'
            OR applied_at IS NOT NULL
        ),
    CONSTRAINT ck_field_applications_area
        CHECK (
            treated_area_ha IS NULL
            OR treated_area_ha > 0
        ),
    CONSTRAINT ck_field_applications_weather
        CHECK (
            weather_snapshot IS NULL
            OR jsonb_typeof(weather_snapshot) = 'object'
        ),
    CONSTRAINT ck_field_applications_equipment
        CHECK (
            equipment_snapshot IS NULL
            OR jsonb_typeof(equipment_snapshot) = 'object'
        ),
    CONSTRAINT ck_field_applications_notes
        CHECK (
            notes_i18n IS NULL
            OR shared.is_valid_i18n_text(notes_i18n)
        )
);

CREATE INDEX ix_field_applications_history
    ON tenant.field_applications (
        organization_id,
        crop_cycle_id,
        applied_at DESC
    );

CREATE TABLE tenant.application_components (
    organization_id        UUID NOT NULL,
    id                     UUID NOT NULL DEFAULT gen_random_uuid(),
    field_application_id   UUID NOT NULL,
    sequence_no            SMALLINT NOT NULL,
    component_type         catalog.mixture_component_type NOT NULL,
    active_ingredient_id   UUID,
    biological_agent_id    UUID,
    registered_use_pattern_id UUID,
    external_component_code VARCHAR(150),
    rate_metadata          JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_application_components
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_application_components_application
        FOREIGN KEY (organization_id, field_application_id)
        REFERENCES tenant.field_applications (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_application_components_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES catalog.active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_application_components_agent
        FOREIGN KEY (biological_agent_id)
        REFERENCES agronomy.biological_control_agents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_application_components_use_pattern
        FOREIGN KEY (registered_use_pattern_id)
        REFERENCES catalog.registered_use_patterns (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_application_components_sequence
        CHECK (sequence_no > 0),
    CONSTRAINT ck_application_components_reference
        CHECK (
            num_nonnulls(
                active_ingredient_id,
                biological_agent_id,
                external_component_code
            ) = 1
        ),
    CONSTRAINT ck_application_components_kind
        CHECK (
            (
                component_type = 'ACTIVE_INGREDIENT'
                AND active_ingredient_id IS NOT NULL
            )
            OR (
                component_type = 'BIOLOGICAL_AGENT'
                AND biological_agent_id IS NOT NULL
            )
            OR (
                component_type NOT IN (
                    'ACTIVE_INGREDIENT',
                    'BIOLOGICAL_AGENT'
                )
                AND external_component_code IS NOT NULL
            )
        ),
    CONSTRAINT ck_application_components_rate
        CHECK (jsonb_typeof(rate_metadata) = 'object'),
    CONSTRAINT uq_application_components_sequence
        UNIQUE (
            organization_id,
            field_application_id,
            sequence_no
        )
);

CREATE TRIGGER trg_mixture_rules_updated_at
BEFORE UPDATE ON catalog.mixture_rules
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_residual_rules_updated_at
BEFORE UPDATE ON catalog.residual_effect_rules
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_field_applications_updated_at
BEFORE UPDATE ON tenant.field_applications
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_mixture_rules_immutable
BEFORE UPDATE OR DELETE ON catalog.mixture_rules
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_residual_rules_immutable
BEFORE UPDATE OR DELETE ON catalog.residual_effect_rules
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

GRANT SELECT
    ON catalog.mixture_rules,
       catalog.mixture_rule_components,
       catalog.residual_effect_rules
    TO agrisentry_runtime, agrisentry_worker;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON catalog.mixture_rules,
       catalog.mixture_rule_components,
       catalog.residual_effect_rules
    TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '034_v2_mixtures_carryover_history',
    'Mixture restrictions, carryover rules and tenant application history'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
