-- AgriSentry - Cotton
-- V2 Part 4A.1 / Migration 030
-- Crop cycles and universal scouting
-- Requires V2 Parts 2 and 3.

BEGIN;

DO $types$
BEGIN
    IF to_regtype('tenant.crop_cycle_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.crop_cycle_status AS ENUM (
                'DRAFT','PLANNED','ACTIVE','HARVESTED','CANCELED','ARCHIVED'
            )
        $ddl$;
    END IF;

    IF to_regtype('tenant.scouting_session_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.scouting_session_status AS ENUM (
                'DRAFT','IN_PROGRESS','COMPLETED','CANCELED'
            )
        $ddl$;
    END IF;

    IF to_regtype('tenant.observation_state') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.observation_state AS ENUM (
                'DETECTED','NOT_DETECTED','RESOLVED','UNKNOWN'
            )
        $ddl$;
    END IF;

    IF to_regtype('tenant.data_verification_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.data_verification_status AS ENUM (
                'UNVERIFIED','PENDING_REVIEW','VERIFIED','REJECTED'
            )
        $ddl$;
    END IF;
END;
$types$;

CREATE TABLE tenant.field_crop_cycles (
    organization_id        UUID NOT NULL,
    id                     UUID NOT NULL DEFAULT gen_random_uuid(),
    field_id               UUID NOT NULL,
    crop_id                UUID NOT NULL,
    cultivar_id            UUID,
    technology_stack_id    UUID,
    season_code            VARCHAR(50) NOT NULL,
    status                 tenant.crop_cycle_status NOT NULL DEFAULT 'DRAFT',
    planting_date          DATE,
    emergence_at           TIMESTAMPTZ,
    harvest_date           DATE,
    timezone               VARCHAR(64) NOT NULL,
    planned_population_ha  NUMERIC(12,2),
    row_spacing_m          NUMERIC(6,3),
    irrigated              BOOLEAN,
    cultivar_verification  tenant.data_verification_status NOT NULL DEFAULT 'UNVERIFIED',
    stack_verification     tenant.data_verification_status NOT NULL DEFAULT 'UNVERIFIED',
    notes_i18n             JSONB,
    created_by             UUID,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_field_crop_cycles PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_field_crop_cycles_organization
        FOREIGN KEY (organization_id) REFERENCES mipd.organizations (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_field_crop_cycles_field
        FOREIGN KEY (field_id) REFERENCES mipd.fields (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_field_crop_cycles_crop
        FOREIGN KEY (crop_id) REFERENCES catalog.crops (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_field_crop_cycles_cultivar
        FOREIGN KEY (cultivar_id) REFERENCES catalog.cultivars (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_field_crop_cycles_stack
        FOREIGN KEY (technology_stack_id) REFERENCES catalog.technology_stacks (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_field_crop_cycles_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_field_crop_cycles_season CHECK (btrim(season_code) <> ''),
    CONSTRAINT ck_field_crop_cycles_dates CHECK (
        harvest_date IS NULL OR planting_date IS NULL OR harvest_date >= planting_date
    ),
    CONSTRAINT ck_field_crop_cycles_population CHECK (
        planned_population_ha IS NULL OR planned_population_ha > 0
    ),
    CONSTRAINT ck_field_crop_cycles_spacing CHECK (
        row_spacing_m IS NULL OR row_spacing_m > 0
    ),
    CONSTRAINT ck_field_crop_cycles_notes CHECK (
        notes_i18n IS NULL OR shared.is_valid_i18n_text(notes_i18n)
    ),
    CONSTRAINT ck_field_crop_cycles_active_requirements CHECK (
        status NOT IN ('ACTIVE','HARVESTED')
        OR (planting_date IS NOT NULL AND emergence_at IS NOT NULL AND cultivar_id IS NOT NULL)
    ),
    CONSTRAINT uq_field_crop_cycles_field_season
        UNIQUE (organization_id, field_id, season_code)
);

CREATE INDEX ix_field_crop_cycles_status
    ON tenant.field_crop_cycles (organization_id, status, season_code);

CREATE TABLE tenant.scouting_sessions (
    organization_id   UUID NOT NULL,
    id                UUID NOT NULL DEFAULT gen_random_uuid(),
    crop_cycle_id     UUID NOT NULL,
    status            tenant.scouting_session_status NOT NULL DEFAULT 'DRAFT',
    started_at        TIMESTAMPTZ NOT NULL,
    completed_at      TIMESTAMPTZ,
    method_summary    JSONB NOT NULL DEFAULT '{}'::JSONB,
    weather_snapshot  JSONB,
    notes_i18n        JSONB,
    created_by        UUID,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_scouting_sessions PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_scouting_sessions_cycle
        FOREIGN KEY (organization_id, crop_cycle_id)
        REFERENCES tenant.field_crop_cycles (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_scouting_sessions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_scouting_sessions_time CHECK (
        completed_at IS NULL OR completed_at >= started_at
    ),
    CONSTRAINT ck_scouting_sessions_method CHECK (
        jsonb_typeof(method_summary) = 'object'
    ),
    CONSTRAINT ck_scouting_sessions_weather CHECK (
        weather_snapshot IS NULL OR jsonb_typeof(weather_snapshot) = 'object'
    ),
    CONSTRAINT ck_scouting_sessions_notes CHECK (
        notes_i18n IS NULL OR shared.is_valid_i18n_text(notes_i18n)
    ),
    CONSTRAINT ck_scouting_sessions_completion CHECK (
        status <> 'COMPLETED' OR completed_at IS NOT NULL
    )
);

CREATE INDEX ix_scouting_sessions_cycle_time
    ON tenant.scouting_sessions (
        organization_id, crop_cycle_id, started_at DESC
    );

CREATE TABLE tenant.scouting_observations (
    organization_id       UUID NOT NULL,
    id                    UUID NOT NULL DEFAULT gen_random_uuid(),
    scouting_session_id   UUID NOT NULL,
    biological_target_id  UUID NOT NULL,
    sampling_method_id    UUID,
    observation_state     tenant.observation_state NOT NULL DEFAULT 'DETECTED',
    observed_at           TIMESTAMPTZ NOT NULL,
    point_geometry        public.geometry(Point, 4326),
    evidence_metadata     JSONB NOT NULL DEFAULT '{}'::JSONB,
    notes_i18n            JSONB,
    created_by            UUID,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_scouting_observations PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_scouting_observations_session
        FOREIGN KEY (organization_id, scouting_session_id)
        REFERENCES tenant.scouting_sessions (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_scouting_observations_target
        FOREIGN KEY (biological_target_id)
        REFERENCES agronomy.biological_targets (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_scouting_observations_method
        FOREIGN KEY (sampling_method_id)
        REFERENCES agronomy.sampling_methods (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_scouting_observations_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_scouting_observations_point CHECK (
        point_geometry IS NULL OR (
            ST_SRID(point_geometry) = 4326
            AND GeometryType(point_geometry) = 'POINT'
            AND ST_IsValid(point_geometry)
        )
    ),
    CONSTRAINT ck_scouting_observations_evidence CHECK (
        jsonb_typeof(evidence_metadata) = 'object'
    ),
    CONSTRAINT ck_scouting_observations_notes CHECK (
        notes_i18n IS NULL OR shared.is_valid_i18n_text(notes_i18n)
    )
);

CREATE INDEX ix_scouting_observations_session_target
    ON tenant.scouting_observations (
        organization_id, scouting_session_id, biological_target_id
    );

CREATE INDEX ix_scouting_observations_point
    ON tenant.scouting_observations USING GIST (point_geometry)
    WHERE point_geometry IS NOT NULL;

CREATE TABLE tenant.observation_measurements (
    organization_id       UUID NOT NULL,
    id                    UUID NOT NULL DEFAULT gen_random_uuid(),
    observation_id        UUID NOT NULL,
    monitoring_metric_id  UUID NOT NULL,
    numeric_value         NUMERIC,
    integer_value         BIGINT,
    boolean_value         BOOLEAN,
    ordinal_value         VARCHAR(100),
    sample_count          INTEGER,
    unit_code_override    VARCHAR(50),
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_observation_measurements PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_observation_measurements_observation
        FOREIGN KEY (organization_id, observation_id)
        REFERENCES tenant.scouting_observations (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_observation_measurements_metric
        FOREIGN KEY (monitoring_metric_id)
        REFERENCES agronomy.monitoring_metrics (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_observation_measurements_one_value CHECK (
        num_nonnulls(numeric_value, integer_value, boolean_value, ordinal_value) = 1
    ),
    CONSTRAINT ck_observation_measurements_sample_count CHECK (
        sample_count IS NULL OR sample_count > 0
    ),
    CONSTRAINT ck_observation_measurements_unit CHECK (
        unit_code_override IS NULL OR btrim(unit_code_override) <> ''
    ),
    CONSTRAINT uq_observation_measurements_metric
        UNIQUE (organization_id, observation_id, monitoring_metric_id)
);

CREATE OR REPLACE FUNCTION tenant.assert_field_cycle_context()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, mipd, catalog, tenant
AS $$
DECLARE
    field_organization_id UUID;
    cultivar_crop_id UUID;
    verified_stack BOOLEAN;
BEGIN
    SELECT organization_id
    INTO field_organization_id
    FROM mipd.fields
    WHERE id = NEW.field_id;

    IF field_organization_id IS NULL THEN
        RAISE EXCEPTION 'Field % does not exist', NEW.field_id
            USING ERRCODE = '23503';
    END IF;

    IF field_organization_id <> NEW.organization_id THEN
        RAISE EXCEPTION 'Field tenant mismatch'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.cultivar_id IS NOT NULL THEN
        SELECT crop_id INTO cultivar_crop_id
        FROM catalog.cultivars
        WHERE id = NEW.cultivar_id;

        IF cultivar_crop_id IS NULL OR cultivar_crop_id <> NEW.crop_id THEN
            RAISE EXCEPTION 'Cultivar and crop mismatch'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF NEW.technology_stack_id IS NOT NULL AND NEW.cultivar_id IS NOT NULL THEN
        SELECT EXISTS (
            SELECT 1
            FROM catalog.cultivar_technology_stacks AS link
            WHERE link.cultivar_id = NEW.cultivar_id
              AND link.technology_stack_id = NEW.technology_stack_id
              AND link.verification_status IN ('APPROVED','PUBLISHED')
        )
        INTO verified_stack;

        IF verified_stack THEN
            NEW.stack_verification := 'VERIFIED';
        ELSE
            NEW.stack_verification := 'UNVERIFIED';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

ALTER FUNCTION tenant.assert_field_cycle_context()
    OWNER TO agrisentry_admin;

CREATE TRIGGER trg_field_crop_cycles_context
BEFORE INSERT OR UPDATE OF
    organization_id, field_id, crop_id, cultivar_id, technology_stack_id
ON tenant.field_crop_cycles
FOR EACH ROW EXECUTE FUNCTION tenant.assert_field_cycle_context();

CREATE TRIGGER trg_field_crop_cycles_updated_at
BEFORE UPDATE ON tenant.field_crop_cycles
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_scouting_sessions_updated_at
BEFORE UPDATE ON tenant.scouting_sessions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_scouting_observations_updated_at
BEFORE UPDATE ON tenant.scouting_observations
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

INSERT INTO audit.schema_migrations (version, description)
VALUES (
    '030_v2_operational_cycles_scouting',
    'Crop cycles and universal scouting with typed measurements'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
