-- MIPD-Algodao - Initial PostgreSQL schema
-- Target: PostgreSQL 15+
-- Migration style: one-way, transaction-wrapped initial migration

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE SCHEMA IF NOT EXISTS mipd;
SET LOCAL search_path TO mipd, public;

-- -----------------------------------------------------------------------------
-- Domains and enum types
-- -----------------------------------------------------------------------------

CREATE DOMAIN locale_tag AS VARCHAR(35)
    CHECK (
        VALUE = btrim(VALUE)
        AND VALUE ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'
    );

CREATE TYPE organization_role AS ENUM (
    'OWNER',
    'ADMIN',
    'AGRONOMIST',
    'SCOUT',
    'VIEWER'
);

CREATE TYPE weed_growth_class AS ENUM (
    'BROADLEAF',
    'GRASS',
    'SEDGE',
    'OTHER'
);

CREATE TYPE scouting_pressure AS ENUM (
    'LOW',
    'MEDIUM',
    'HIGH'
);

CREATE TYPE scouting_state AS ENUM (
    'DETECTED',
    'RESOLVED'
);

CREATE TYPE efficacy_level AS ENUM (
    'NONE',
    'LOW',
    'MODERATE',
    'HIGH'
);

CREATE TYPE application_mode AS ENUM (
    'PRE_EMERGENCE',
    'POST_EMERGENCE_BROADCAST',
    'POST_EMERGENCE_DIRECTED',
    'POST_EMERGENCE_SHIELDED',
    'SPOT_TREATMENT',
    'OTHER'
);

CREATE TYPE technical_record_status AS ENUM (
    'DRAFT',
    'APPROVED',
    'RETIRED'
);

-- -----------------------------------------------------------------------------
-- Reusable validation and trigger functions
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION is_valid_i18n_text(
    value JSONB,
    allow_empty_object BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE plpgsql
IMMUTABLE
PARALLEL SAFE
AS $$
BEGIN
    IF value IS NULL OR jsonb_typeof(value) <> 'object' THEN
        RETURN FALSE;
    END IF;

    IF NOT allow_empty_object AND value = '{}'::JSONB THEN
        RETURN FALSE;
    END IF;

    RETURN NOT EXISTS (
        SELECT 1
        FROM jsonb_each(value) AS item(locale, translated_value)
        WHERE item.locale !~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'
           OR jsonb_typeof(item.translated_value) <> 'string'
           OR btrim(item.translated_value #>> '{}') = ''
    );
END;
$$;

CREATE OR REPLACE FUNCTION array_has_unique_elements(value ANYARRAY)
RETURNS BOOLEAN
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
AS $$
    SELECT value IS NOT NULL
       AND cardinality(value) = (
            SELECT count(DISTINCT element)
            FROM unnest(value) AS element
       );
$$;

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION assert_valid_timezone()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_timezone_names
        WHERE name = NEW.timezone
    ) THEN
        RAISE EXCEPTION 'Invalid IANA time zone: %', NEW.timezone
            USING ERRCODE = '22023';
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION assert_scouting_actor_membership()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM fields AS f
        JOIN organization_members AS om
          ON om.organization_id = f.organization_id
         AND om.user_id = NEW.created_by
        WHERE f.id = NEW.field_id
    ) THEN
        RAISE EXCEPTION
            'User % is not a member of the organization that owns field %',
            NEW.created_by,
            NEW.field_id
            USING ERRCODE = '23503';
    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION prevent_scouting_log_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'scouting_logs is append-only; record a new DETECTED or RESOLVED event instead'
        USING ERRCODE = '55000';
END;
$$;

-- -----------------------------------------------------------------------------
-- Tenancy, users and jurisdictions
-- -----------------------------------------------------------------------------

CREATE TABLE jurisdictions (
    code                VARCHAR(32) PRIMARY KEY,
    country_code        CHAR(2) NOT NULL,
    names_i18n          JSONB NOT NULL,
    regulatory_body_i18n JSONB,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_jurisdictions_code
        CHECK (code ~ '^[A-Z]{2}(-[A-Z0-9]{2,8})*$'),
    CONSTRAINT ck_jurisdictions_country_code
        CHECK (country_code ~ '^[A-Z]{2}$'),
    CONSTRAINT ck_jurisdictions_names_i18n
        CHECK (is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_jurisdictions_regulatory_body_i18n
        CHECK (
            regulatory_body_i18n IS NULL
            OR is_valid_i18n_text(regulatory_body_i18n)
        )
);

CREATE TABLE users (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email                 VARCHAR(320) NOT NULL,
    full_name             VARCHAR(200) NOT NULL,
    preferred_locale      locale_tag NOT NULL DEFAULT 'pt-BR',
    external_auth_subject VARCHAR(255),
    is_active             BOOLEAN NOT NULL DEFAULT TRUE,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_users_email_trimmed
        CHECK (email = btrim(email) AND position('@' IN email) > 1),
    CONSTRAINT ck_users_full_name
        CHECK (btrim(full_name) <> ''),
    CONSTRAINT uq_users_external_auth_subject
        UNIQUE (external_auth_subject)
);

CREATE UNIQUE INDEX uq_users_email_ci
    ON users (lower(email));

CREATE TABLE organizations (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug                 VARCHAR(100) NOT NULL,
    name                 VARCHAR(200) NOT NULL,
    default_locale       locale_tag NOT NULL DEFAULT 'pt-BR',
    default_timezone     VARCHAR(64) NOT NULL DEFAULT 'America/Sao_Paulo',
    jurisdiction_code    VARCHAR(32) NOT NULL,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_organizations_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_organizations_slug
        CHECK (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
    CONSTRAINT ck_organizations_name
        CHECK (btrim(name) <> ''),
    CONSTRAINT uq_organizations_slug
        UNIQUE (slug)
);

CREATE TABLE organization_members (
    organization_id UUID NOT NULL,
    user_id          UUID NOT NULL,
    role             organization_role NOT NULL,
    joined_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_organization_members
        PRIMARY KEY (organization_id, user_id),
    CONSTRAINT fk_organization_members_organization
        FOREIGN KEY (organization_id)
        REFERENCES organizations (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_organization_members_user
        FOREIGN KEY (user_id)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

-- -----------------------------------------------------------------------------
-- Cotton management rules and phenological stages
-- -----------------------------------------------------------------------------

CREATE TABLE crop_management_rules (
    jurisdiction_code VARCHAR(32) NOT NULL,
    crop_code         VARCHAR(32) NOT NULL DEFAULT 'COTTON',
    effective_from    TIMESTAMPTZ NOT NULL,
    effective_to      TIMESTAMPTZ,
    pcpi_start_dae    SMALLINT NOT NULL,
    pcpi_end_dae      SMALLINT NOT NULL,
    notes_i18n        JSONB,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_crop_management_rules
        PRIMARY KEY (jurisdiction_code, crop_code, effective_from),
    CONSTRAINT fk_crop_management_rules_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_crop_management_rules_crop_code
        CHECK (crop_code ~ '^[A-Z][A-Z0-9_]*$'),
    CONSTRAINT ck_crop_management_rules_effective_window
        CHECK (effective_to IS NULL OR effective_to > effective_from),
    CONSTRAINT ck_crop_management_rules_pcpi
        CHECK (
            pcpi_start_dae >= 0
            AND pcpi_end_dae >= pcpi_start_dae
        ),
    CONSTRAINT ck_crop_management_rules_notes_i18n
        CHECK (notes_i18n IS NULL OR is_valid_i18n_text(notes_i18n)),
    CONSTRAINT ex_crop_management_rules_no_overlap
        EXCLUDE USING gist (
            jurisdiction_code WITH =,
            crop_code WITH =,
            tstzrange(
                effective_from,
                COALESCE(effective_to, 'infinity'::TIMESTAMPTZ),
                '[)'
            ) WITH &&
        )
        DEFERRABLE INITIALLY IMMEDIATE
);

CREATE TABLE crop_stages (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    jurisdiction_code VARCHAR(32) NOT NULL,
    crop_code         VARCHAR(32) NOT NULL DEFAULT 'COTTON',
    stage_code        VARCHAR(16) NOT NULL,
    names_i18n        JSONB NOT NULL,
    descriptions_i18n JSONB,
    dae_start         SMALLINT NOT NULL,
    dae_end           SMALLINT NOT NULL,
    display_order     SMALLINT NOT NULL,
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    dae_range         INT4RANGE GENERATED ALWAYS AS (
        int4range(dae_start::INTEGER, dae_end::INTEGER + 1, '[)')
    ) STORED,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_crop_stages_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_crop_stages_crop_code
        CHECK (crop_code ~ '^[A-Z][A-Z0-9_]*$'),
    CONSTRAINT ck_crop_stages_stage_code
        CHECK (stage_code ~ '^[A-Z][A-Z0-9_]*$'),
    CONSTRAINT ck_crop_stages_names_i18n
        CHECK (is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_crop_stages_descriptions_i18n
        CHECK (
            descriptions_i18n IS NULL
            OR is_valid_i18n_text(descriptions_i18n)
        ),
    CONSTRAINT ck_crop_stages_dae_interval
        CHECK (dae_start >= 0 AND dae_end >= dae_start),
    CONSTRAINT ck_crop_stages_display_order
        CHECK (display_order >= 0),
    CONSTRAINT uq_crop_stages_natural_key
        UNIQUE (jurisdiction_code, crop_code, stage_code),
    CONSTRAINT uq_crop_stages_display_order
        UNIQUE (jurisdiction_code, crop_code, display_order),
    CONSTRAINT uq_crop_stages_id_jurisdiction
        UNIQUE (id, jurisdiction_code),
    CONSTRAINT ex_crop_stages_no_active_overlap
        EXCLUDE USING gist (
            jurisdiction_code WITH =,
            crop_code WITH =,
            dae_range WITH &&
        )
        WHERE (is_active)
        DEFERRABLE INITIALLY IMMEDIATE
);

-- -----------------------------------------------------------------------------
-- Weed and herbicide technical catalog
-- -----------------------------------------------------------------------------

CREATE TABLE weed_species (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    scientific_name      VARCHAR(255) NOT NULL,
    common_names_i18n    JSONB NOT NULL,
    descriptions_i18n    JSONB,
    growth_class         weed_growth_class NOT NULL,
    eppo_code            VARCHAR(16),
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_weed_species_scientific_name
        CHECK (btrim(scientific_name) <> ''),
    CONSTRAINT ck_weed_species_common_names_i18n
        CHECK (is_valid_i18n_text(common_names_i18n)),
    CONSTRAINT ck_weed_species_descriptions_i18n
        CHECK (
            descriptions_i18n IS NULL
            OR is_valid_i18n_text(descriptions_i18n)
        ),
    CONSTRAINT uq_weed_species_eppo_code
        UNIQUE (eppo_code)
);

CREATE UNIQUE INDEX uq_weed_species_scientific_name_ci
    ON weed_species (lower(scientific_name));

CREATE TABLE chemical_groups (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    canonical_name    VARCHAR(255) NOT NULL,
    names_i18n        JSONB NOT NULL,
    descriptions_i18n JSONB,
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_chemical_groups_canonical_name
        CHECK (btrim(canonical_name) <> ''),
    CONSTRAINT ck_chemical_groups_names_i18n
        CHECK (is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_chemical_groups_descriptions_i18n
        CHECK (
            descriptions_i18n IS NULL
            OR is_valid_i18n_text(descriptions_i18n)
        )
);

CREATE UNIQUE INDEX uq_chemical_groups_canonical_name_ci
    ON chemical_groups (lower(canonical_name));

CREATE TABLE mechanisms_of_action (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    hrac_code         VARCHAR(32) NOT NULL,
    wssa_code         VARCHAR(32),
    names_i18n        JSONB NOT NULL,
    descriptions_i18n JSONB,
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_mechanisms_of_action_hrac_code
        CHECK (btrim(hrac_code) <> ''),
    CONSTRAINT ck_mechanisms_of_action_wssa_code
        CHECK (wssa_code IS NULL OR btrim(wssa_code) <> ''),
    CONSTRAINT ck_mechanisms_of_action_names_i18n
        CHECK (is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_mechanisms_of_action_descriptions_i18n
        CHECK (
            descriptions_i18n IS NULL
            OR is_valid_i18n_text(descriptions_i18n)
        ),
    CONSTRAINT uq_mechanisms_of_action_hrac_code
        UNIQUE (hrac_code),
    CONSTRAINT uq_mechanisms_of_action_wssa_code
        UNIQUE (wssa_code)
);

CREATE TABLE active_ingredients (
    id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    canonical_name         VARCHAR(255) NOT NULL,
    display_names_i18n     JSONB NOT NULL,
    descriptions_i18n      JSONB,
    chemical_group_id      UUID NOT NULL,
    mechanism_of_action_id UUID NOT NULL,
    cas_number             VARCHAR(32),
    is_active              BOOLEAN NOT NULL DEFAULT TRUE,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_active_ingredients_chemical_group
        FOREIGN KEY (chemical_group_id)
        REFERENCES chemical_groups (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_active_ingredients_mechanism
        FOREIGN KEY (mechanism_of_action_id)
        REFERENCES mechanisms_of_action (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_active_ingredients_canonical_name
        CHECK (btrim(canonical_name) <> ''),
    CONSTRAINT ck_active_ingredients_display_names_i18n
        CHECK (is_valid_i18n_text(display_names_i18n)),
    CONSTRAINT ck_active_ingredients_descriptions_i18n
        CHECK (
            descriptions_i18n IS NULL
            OR is_valid_i18n_text(descriptions_i18n)
        ),
    CONSTRAINT ck_active_ingredients_cas_number
        CHECK (cas_number IS NULL OR btrim(cas_number) <> ''),
    CONSTRAINT uq_active_ingredients_cas_number
        UNIQUE (cas_number)
);

CREATE UNIQUE INDEX uq_active_ingredients_canonical_name_ci
    ON active_ingredients (lower(canonical_name));

-- Relationship table: active ingredient x weed species x jurisdiction.
-- The composite primary key is also the uniqueness guarantee for this relation.
CREATE TABLE weed_herbicide_matrix (
    active_ingredient_id UUID NOT NULL,
    weed_species_id      UUID NOT NULL,
    jurisdiction_code    VARCHAR(32) NOT NULL,
    efficacy             efficacy_level NOT NULL,
    is_effective         BOOLEAN NOT NULL,
    rationale_i18n       JSONB,
    source_reference     TEXT NOT NULL,
    validated_at         TIMESTAMPTZ NOT NULL,
    validated_by         UUID,
    record_status        technical_record_status NOT NULL DEFAULT 'DRAFT',
    approved_at          TIMESTAMPTZ,
    approved_by          UUID,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_weed_herbicide_matrix
        PRIMARY KEY (
            active_ingredient_id,
            weed_species_id,
            jurisdiction_code
        ),
    CONSTRAINT fk_weed_herbicide_matrix_active_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_weed_herbicide_matrix_weed_species
        FOREIGN KEY (weed_species_id)
        REFERENCES weed_species (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_weed_herbicide_matrix_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_weed_herbicide_matrix_validated_by
        FOREIGN KEY (validated_by)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_weed_herbicide_matrix_approved_by
        FOREIGN KEY (approved_by)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_weed_herbicide_matrix_efficacy_consistency
        CHECK (
            (efficacy = 'NONE' AND is_effective = FALSE)
            OR efficacy = 'LOW'
            OR (efficacy IN ('MODERATE', 'HIGH') AND is_effective = TRUE)
        ),
    CONSTRAINT ck_weed_herbicide_matrix_rationale_i18n
        CHECK (
            rationale_i18n IS NULL
            OR is_valid_i18n_text(rationale_i18n)
        ),
    CONSTRAINT ck_weed_herbicide_matrix_source_reference
        CHECK (btrim(source_reference) <> ''),
    CONSTRAINT ck_weed_herbicide_matrix_approval
        CHECK (
            record_status <> 'APPROVED'
            OR (approved_at IS NOT NULL AND approved_by IS NOT NULL)
        )
);

-- Relationship table: active ingredient x phenological stage x jurisdiction.
-- The composite primary key prevents duplicate safety rules.
CREATE TABLE stage_restrictions (
    active_ingredient_id UUID NOT NULL,
    crop_stage_id        UUID NOT NULL,
    jurisdiction_code    VARCHAR(32) NOT NULL,
    is_allowed           BOOLEAN NOT NULL,
    application_modes    application_mode[] NOT NULL DEFAULT '{}',
    restriction_i18n     JSONB,
    source_reference     TEXT NOT NULL,
    validated_at         TIMESTAMPTZ NOT NULL,
    validated_by         UUID,
    record_status        technical_record_status NOT NULL DEFAULT 'DRAFT',
    approved_at          TIMESTAMPTZ,
    approved_by          UUID,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_stage_restrictions
        PRIMARY KEY (
            active_ingredient_id,
            crop_stage_id,
            jurisdiction_code
        ),
    CONSTRAINT fk_stage_restrictions_active_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_stage_restrictions_stage_jurisdiction
        FOREIGN KEY (crop_stage_id, jurisdiction_code)
        REFERENCES crop_stages (id, jurisdiction_code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_stage_restrictions_validated_by
        FOREIGN KEY (validated_by)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_stage_restrictions_approved_by
        FOREIGN KEY (approved_by)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_stage_restrictions_application_modes
        CHECK (
            array_has_unique_elements(application_modes)
            AND (
                (is_allowed = TRUE AND cardinality(application_modes) > 0)
                OR (is_allowed = FALSE AND cardinality(application_modes) = 0)
            )
        ),
    CONSTRAINT ck_stage_restrictions_restriction_i18n
        CHECK (
            restriction_i18n IS NULL
            OR is_valid_i18n_text(restriction_i18n)
        ),
    CONSTRAINT ck_stage_restrictions_source_reference
        CHECK (btrim(source_reference) <> ''),
    CONSTRAINT ck_stage_restrictions_approval
        CHECK (
            record_status <> 'APPROVED'
            OR (approved_at IS NOT NULL AND approved_by IS NOT NULL)
        )
);

-- -----------------------------------------------------------------------------
-- Operational fields and append-only scouting history
-- -----------------------------------------------------------------------------

CREATE TABLE fields (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id   UUID NOT NULL,
    jurisdiction_code VARCHAR(32) NOT NULL,
    crop_code         VARCHAR(32) NOT NULL DEFAULT 'COTTON',
    season_code       VARCHAR(32) NOT NULL,
    external_code     VARCHAR(100),
    name              VARCHAR(200) NOT NULL,
    emergence_at      TIMESTAMPTZ NOT NULL,
    timezone          VARCHAR(64) NOT NULL,
    area_hectares     NUMERIC(12, 4),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_by        UUID NOT NULL,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_fields_organization
        FOREIGN KEY (organization_id)
        REFERENCES organizations (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_fields_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_fields_created_by_membership
        FOREIGN KEY (organization_id, created_by)
        REFERENCES organization_members (organization_id, user_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_fields_crop_code
        CHECK (crop_code ~ '^[A-Z][A-Z0-9_]*$'),
    CONSTRAINT ck_fields_season_code
        CHECK (btrim(season_code) <> ''),
    CONSTRAINT ck_fields_external_code
        CHECK (external_code IS NULL OR btrim(external_code) <> ''),
    CONSTRAINT ck_fields_name
        CHECK (btrim(name) <> ''),
    CONSTRAINT ck_fields_area_hectares
        CHECK (area_hectares IS NULL OR area_hectares > 0)
);

CREATE UNIQUE INDEX uq_fields_name_per_season_ci
    ON fields (organization_id, lower(name), season_code);

CREATE UNIQUE INDEX uq_fields_external_code_per_organization
    ON fields (organization_id, external_code)
    WHERE external_code IS NOT NULL;

CREATE TABLE scouting_logs (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    field_id        UUID NOT NULL,
    weed_species_id UUID NOT NULL,
    state           scouting_state NOT NULL,
    pressure        scouting_pressure,
    observed_at     TIMESTAMPTZ NOT NULL,
    notes_i18n      JSONB,
    latitude        NUMERIC(9, 6),
    longitude       NUMERIC(9, 6),
    created_by      UUID NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_scouting_logs_field
        FOREIGN KEY (field_id)
        REFERENCES fields (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_scouting_logs_weed_species
        FOREIGN KEY (weed_species_id)
        REFERENCES weed_species (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_scouting_logs_created_by
        FOREIGN KEY (created_by)
        REFERENCES users (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_scouting_logs_state_pressure
        CHECK (
            (state = 'DETECTED' AND pressure IS NOT NULL)
            OR (state = 'RESOLVED' AND pressure IS NULL)
        ),
    CONSTRAINT ck_scouting_logs_notes_i18n
        CHECK (notes_i18n IS NULL OR is_valid_i18n_text(notes_i18n)),
    CONSTRAINT ck_scouting_logs_latitude
        CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    CONSTRAINT ck_scouting_logs_longitude
        CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
    CONSTRAINT ck_scouting_logs_coordinates_pair
        CHECK (
            (latitude IS NULL AND longitude IS NULL)
            OR (latitude IS NOT NULL AND longitude IS NOT NULL)
        )
);

-- -----------------------------------------------------------------------------
-- Indexes aligned with dashboard and administrative queries
-- -----------------------------------------------------------------------------

CREATE INDEX ix_crop_management_rules_current_lookup
    ON crop_management_rules (
        jurisdiction_code,
        crop_code,
        effective_from DESC
    );

CREATE INDEX ix_crop_stages_dae_lookup
    ON crop_stages USING gist (dae_range)
    WHERE is_active;

CREATE INDEX ix_crop_stages_context_lookup
    ON crop_stages (jurisdiction_code, crop_code, display_order)
    WHERE is_active;

CREATE INDEX ix_weed_species_common_names_gin
    ON weed_species USING gin (common_names_i18n jsonb_path_ops);

CREATE INDEX ix_active_ingredients_display_names_gin
    ON active_ingredients USING gin (display_names_i18n jsonb_path_ops);

CREATE INDEX ix_weed_herbicide_matrix_dashboard
    ON weed_herbicide_matrix (
        weed_species_id,
        jurisdiction_code,
        active_ingredient_id
    )
    WHERE is_active
      AND is_effective
      AND record_status = 'APPROVED';

CREATE INDEX ix_stage_restrictions_dashboard
    ON stage_restrictions (
        crop_stage_id,
        jurisdiction_code,
        active_ingredient_id
    )
    WHERE is_active
      AND is_allowed
      AND record_status = 'APPROVED';

CREATE INDEX ix_fields_organization_active
    ON fields (organization_id, id)
    WHERE is_active;

CREATE INDEX ix_scouting_logs_latest_state
    ON scouting_logs (
        field_id,
        weed_species_id,
        observed_at DESC,
        created_at DESC,
        id DESC
    );

CREATE INDEX ix_scouting_logs_field_timeline
    ON scouting_logs (field_id, observed_at, id);

-- -----------------------------------------------------------------------------
-- Views used by the dashboard query
-- -----------------------------------------------------------------------------

CREATE VIEW latest_scouting_state AS
SELECT DISTINCT ON (sl.field_id, sl.weed_species_id)
       sl.id,
       sl.field_id,
       sl.weed_species_id,
       sl.state,
       sl.pressure,
       sl.observed_at,
       sl.notes_i18n,
       sl.latitude,
       sl.longitude,
       sl.created_by,
       sl.created_at
FROM scouting_logs AS sl
ORDER BY
    sl.field_id,
    sl.weed_species_id,
    sl.observed_at DESC,
    sl.created_at DESC,
    sl.id DESC;

CREATE VIEW active_field_weeds AS
WITH ordered_events AS (
    SELECT
        sl.*,
        count(*) FILTER (WHERE sl.state = 'RESOLVED') OVER (
            PARTITION BY sl.field_id, sl.weed_species_id
            ORDER BY sl.observed_at, sl.created_at, sl.id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS incident_group,
        row_number() OVER (
            PARTITION BY sl.field_id, sl.weed_species_id
            ORDER BY sl.observed_at DESC, sl.created_at DESC, sl.id DESC
        ) AS latest_rank
    FROM scouting_logs AS sl
),
events_with_start AS (
    SELECT
        oe.*,
        min(oe.observed_at) FILTER (WHERE oe.state = 'DETECTED') OVER (
            PARTITION BY oe.field_id, oe.weed_species_id, oe.incident_group
        ) AS incident_started_at
    FROM ordered_events AS oe
)
SELECT
    ews.id AS latest_scouting_log_id,
    ews.field_id,
    ews.weed_species_id,
    ews.pressure,
    ews.incident_started_at,
    ews.observed_at AS last_observed_at,
    ews.notes_i18n,
    ews.latitude,
    ews.longitude
FROM events_with_start AS ews
WHERE ews.latest_rank = 1
  AND ews.state = 'DETECTED';

-- -----------------------------------------------------------------------------
-- Triggers
-- -----------------------------------------------------------------------------

CREATE TRIGGER trg_jurisdictions_updated_at
BEFORE UPDATE ON jurisdictions
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_users_updated_at
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_organizations_updated_at
BEFORE UPDATE ON organizations
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Organizations use a differently named time-zone column, so a small wrapper
-- validates default_timezone against PostgreSQL's IANA time-zone catalog.
CREATE OR REPLACE FUNCTION assert_valid_organization_timezone()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_timezone_names
        WHERE name = NEW.default_timezone
    ) THEN
        RAISE EXCEPTION 'Invalid IANA time zone: %', NEW.default_timezone
            USING ERRCODE = '22023';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_organizations_timezone
BEFORE INSERT OR UPDATE OF default_timezone ON organizations
FOR EACH ROW
EXECUTE FUNCTION assert_valid_organization_timezone();

CREATE TRIGGER trg_crop_management_rules_updated_at
BEFORE UPDATE ON crop_management_rules
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_crop_stages_updated_at
BEFORE UPDATE ON crop_stages
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_weed_species_updated_at
BEFORE UPDATE ON weed_species
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_chemical_groups_updated_at
BEFORE UPDATE ON chemical_groups
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_mechanisms_of_action_updated_at
BEFORE UPDATE ON mechanisms_of_action
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_active_ingredients_updated_at
BEFORE UPDATE ON active_ingredients
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_weed_herbicide_matrix_updated_at
BEFORE UPDATE ON weed_herbicide_matrix
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_stage_restrictions_updated_at
BEFORE UPDATE ON stage_restrictions
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_fields_updated_at
BEFORE UPDATE ON fields
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_fields_timezone
BEFORE INSERT OR UPDATE OF timezone ON fields
FOR EACH ROW EXECUTE FUNCTION assert_valid_timezone();

CREATE TRIGGER trg_scouting_logs_actor_membership
BEFORE INSERT ON scouting_logs
FOR EACH ROW EXECUTE FUNCTION assert_scouting_actor_membership();

CREATE TRIGGER trg_scouting_logs_append_only
BEFORE UPDATE OR DELETE ON scouting_logs
FOR EACH ROW EXECUTE FUNCTION prevent_scouting_log_mutation();

-- -----------------------------------------------------------------------------
-- Initial non-fictitious configuration
-- -----------------------------------------------------------------------------

INSERT INTO jurisdictions (
    code,
    country_code,
    names_i18n
)
VALUES (
    'BR',
    'BR',
    '{"pt-BR":"Brasil","en":"Brazil"}'::JSONB
)
ON CONFLICT (code) DO NOTHING;

INSERT INTO crop_management_rules (
    jurisdiction_code,
    crop_code,
    effective_from,
    effective_to,
    pcpi_start_dae,
    pcpi_end_dae,
    notes_i18n
)
VALUES (
    'BR',
    'COTTON',
    '1970-01-01 00:00:00+00'::TIMESTAMPTZ,
    NULL,
    8,
    65,
    '{"pt-BR":"Regra inicial do sistema: PCPI inclusivo entre 8 e 65 DAE.","en":"Initial system rule: inclusive CPIP from 8 through 65 DAE."}'::JSONB
)
ON CONFLICT (jurisdiction_code, crop_code, effective_from) DO NOTHING;

-- crop_stages intentionally receives no seed here. Its DAE boundaries must be
-- inserted only after validation against the technical source adopted by the project.

COMMIT;
