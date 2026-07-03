BEGIN;

DO $types$
BEGIN
    IF to_regtype('catalog.company_role_type') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.company_role_type AS ENUM (
            'ORIGINATOR','OWNER','MAINTAINER','TECHNOLOGY_LICENSOR',
            'SEED_PRODUCER','COMMERCIALIZER','DISTRIBUTOR','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.registration_status') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.registration_status AS ENUM (
            'PENDING','ACTIVE','SUSPENDED','CANCELED','EXPIRED','UNKNOWN'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.market_status') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.market_status AS ENUM (
            'AVAILABLE','LIMITED','DISCONTINUED','NOT_CONFIRMED'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.trait_category') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.trait_category AS ENUM (
            'HERBICIDE_TOLERANCE','INSECT_PROTECTION','DISEASE_RESISTANCE',
            'NEMATODE_RESISTANCE','AGRONOMIC_TRAIT','QUALITY_TRAIT','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.event_type') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.event_type AS ENUM (
            'TRANSGENIC_EVENT','GENE_EDITED_EVENT','CONVENTIONAL_TRAIT',
            'STACK_DESCRIPTOR','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.compatibility_status') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.compatibility_status AS ENUM (
            'COMPATIBLE','PARTIALLY_COMPATIBLE','NOT_COMPATIBLE','UNKNOWN'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.rule_effect') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.rule_effect AS ENUM (
            'ALLOW','ALLOW_WITH_CONDITIONS','RESTRICT','PROHIBIT','UNKNOWN'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.application_mode') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.application_mode AS ENUM (
            'SEED_TREATMENT','PRE_PLANT','BURNDOWN','PRE_EMERGENCE',
            'POST_EMERGENCE_BROADCAST','OVER_THE_TOP','DIRECTED_SPRAY',
            'HOODED_SPRAY','LAYBY','SPOT_APPLICATION','SOIL_APPLICATION',
            'FOLIAR_APPLICATION','CHEMIGATION','DESICCATION','DEFOLIATION','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.protection_level') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.protection_level AS ENUM (
            'HIGH_EXPECTED_CONTROL','CONTROL','SUPPRESSION','VARIABLE',
            'NO_EXPECTED_CONTROL','UNKNOWN'
        )$ddl$;
    END IF;
    IF to_regtype('catalog.ingredient_kind') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE catalog.ingredient_kind AS ENUM (
            'HERBICIDE','INSECTICIDE','FUNGICIDE','NEMATICIDE','ACARICIDE',
            'PLANT_GROWTH_REGULATOR','DEFOLIANT','DESICCANT','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.target_category') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.target_category AS ENUM (
            'WEED','INSECT','MITE','DISEASE','PATHOGEN','NEMATODE',
            'MOLLUSK','VERTEBRATE','ABIOTIC_DISORDER','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.target_window_type') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.target_window_type AS ENUM (
            'OCCURRENCE','MONITORING','CRITICAL_CONTROL','DAMAGE_RISK','EDUCATIONAL'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.control_method_type') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.control_method_type AS ENUM (
            'CULTURAL','MECHANICAL','PHYSICAL','BIOLOGICAL','CHEMICAL',
            'GENETIC','BEHAVIORAL','REGULATORY','OTHER'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.metric_value_type') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.metric_value_type AS ENUM (
            'INTEGER','DECIMAL','PERCENTAGE','BOOLEAN','ORDINAL_SCALE',
            'COUNT_PER_UNIT','PRESENCE_ABSENCE'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.threshold_operator') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.threshold_operator AS ENUM (
            'GT','GTE','LT','LTE','EQ','BETWEEN','PRESENCE'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.efficacy_level') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.efficacy_level AS ENUM (
            'NONE','LOW','MODERATE','HIGH','VERY_HIGH','VARIABLE','UNKNOWN'
        )$ddl$;
    END IF;
    IF to_regtype('agronomy.agent_type') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE agronomy.agent_type AS ENUM (
            'BACTERIUM','FUNGUS','VIRUS','ENTOMOPATHOGENIC_NEMATODE',
            'PARASITOID','PREDATOR','OTHER'
        )$ddl$;
    END IF;
END;
$types$;

CREATE OR REPLACE FUNCTION shared.jsonb_sha256(value JSONB)
RETURNS VARCHAR(64)
LANGUAGE sql IMMUTABLE STRICT PARALLEL SAFE
AS $$
    SELECT encode(digest(value::TEXT, 'sha256'), 'hex')
$$;

CREATE OR REPLACE FUNCTION shared.prevent_published_revision_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.status::TEXT = 'PUBLISHED' THEN
            RAISE EXCEPTION 'Published revision %.% cannot be deleted',
                TG_TABLE_SCHEMA, TG_TABLE_NAME USING ERRCODE = '55000';
        END IF;
        RETURN OLD;
    END IF;

    IF OLD.status::TEXT = 'PUBLISHED' THEN
        RAISE EXCEPTION 'Published revision %.% is immutable; create a new revision',
            TG_TABLE_SCHEMA, TG_TABLE_NAME USING ERRCODE = '55000';
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION shared.assert_revision_publication_metadata()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status::TEXT = 'PUBLISHED' THEN
        IF NEW.catalog_release_id IS NULL
           OR NEW.source_document_id IS NULL
           OR NEW.reviewed_by IS NULL
           OR NEW.reviewed_at IS NULL
           OR NEW.published_by IS NULL
           OR NEW.published_at IS NULL THEN
            RAISE EXCEPTION
                'Published revision requires release, source, review and publication metadata'
                USING ERRCODE = '23514';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

GRANT EXECUTE ON FUNCTION shared.jsonb_sha256(JSONB),
    shared.prevent_published_revision_mutation(),
    shared.assert_revision_publication_metadata()
TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations(version, description)
VALUES (
    '020_v2_catalog_shared_types',
    'Catalog and agronomy enums plus immutable revision helpers'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
