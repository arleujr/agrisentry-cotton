-- AgriSentry - Cotton
-- V2 Part 4A.1 / Migration 031
-- Spatial planting areas, stewardship programs, plans and refuge metrics

BEGIN;

DO $types$
BEGIN
    IF to_regtype('spatial.geometry_source') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE spatial.geometry_source AS ENUM (
                'DRAWN','IMPORTED_GEOJSON','IMPORTED_SHAPEFILE','GNSS',
                'EXTERNAL_PROVIDER','SYSTEM_DERIVED','OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('catalog.stewardship_rule_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE catalog.stewardship_rule_type AS ENUM (
                'REFUGE_MINIMUM_AREA','REFUGE_MAXIMUM_DISTANCE',
                'REFUGE_CONFIGURATION','REFUGE_CULTIVAR_REQUIREMENT',
                'REFUGE_PLANTING_WINDOW','REFUGE_TREATMENT_RESTRICTION',
                'REFUGE_MONITORING_REQUIREMENT','SCOUTING_FREQUENCY',
                'RESISTANCE_MONITORING','INSECTICIDE_TRIGGER',
                'MODE_OF_ACTION_ROTATION','VOLUNTEER_CONTROL',
                'POST_HARVEST_CONTROL','DOCUMENTATION_REQUIREMENT','OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('tenant.stewardship_plan_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.stewardship_plan_status AS ENUM (
                'DRAFT','INCOMPLETE','PENDING_VALIDATION','COMPLIANT',
                'NON_COMPLIANT','EXPIRED','CANCELED'
            )
        $ddl$;
    END IF;

    IF to_regtype('spatial.refuge_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE spatial.refuge_type AS ENUM (
                'IN_FIELD','ADJACENT','EXTERNAL_LINKED_FIELD',
                'PERIMETER','BLOCK','STRIP','OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('spatial.spatial_validation_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE spatial.spatial_validation_status AS ENUM (
                'PENDING','VALID','INVALID','INSUFFICIENT_DATA','STALE'
            )
        $ddl$;
    END IF;
END;
$types$;

CREATE TABLE spatial.field_boundaries (
    organization_id    UUID NOT NULL,
    id                 UUID NOT NULL DEFAULT gen_random_uuid(),
    field_id           UUID NOT NULL,
    geometry           public.geometry(MultiPolygon, 4326) NOT NULL,
    source             spatial.geometry_source NOT NULL,
    source_metadata    JSONB NOT NULL DEFAULT '{}'::JSONB,
    valid_from         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    valid_until        TIMESTAMPTZ,
    calculated_area_ha NUMERIC(14,6) NOT NULL,
    geometry_hash      VARCHAR(64) NOT NULL,
    created_by         UUID,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_field_boundaries PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_field_boundaries_organization
        FOREIGN KEY (organization_id) REFERENCES mipd.organizations (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_field_boundaries_field
        FOREIGN KEY (field_id) REFERENCES mipd.fields (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_field_boundaries_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_field_boundaries_metadata CHECK (
        jsonb_typeof(source_metadata) = 'object'
    ),
    CONSTRAINT ck_field_boundaries_validity CHECK (
        valid_until IS NULL OR valid_until > valid_from
    ),
    CONSTRAINT ck_field_boundaries_area CHECK (calculated_area_ha > 0),
    CONSTRAINT ck_field_boundaries_hash CHECK (
        geometry_hash ~ '^[0-9a-f]{64}$'
    )
);

CREATE INDEX ix_field_boundaries_geometry
    ON spatial.field_boundaries USING GIST (geometry);

CREATE UNIQUE INDEX uq_field_boundaries_current
    ON spatial.field_boundaries (organization_id, field_id)
    WHERE valid_until IS NULL;

CREATE TABLE spatial.crop_cycle_planting_areas (
    organization_id    UUID NOT NULL,
    id                 UUID NOT NULL DEFAULT gen_random_uuid(),
    crop_cycle_id      UUID NOT NULL,
    geometry           public.geometry(MultiPolygon, 4326) NOT NULL,
    source             spatial.geometry_source NOT NULL,
    source_metadata    JSONB NOT NULL DEFAULT '{}'::JSONB,
    calculated_area_ha NUMERIC(14,6) NOT NULL,
    geometry_hash      VARCHAR(64) NOT NULL,
    is_primary         BOOLEAN NOT NULL DEFAULT TRUE,
    created_by         UUID,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_crop_cycle_planting_areas PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_crop_cycle_planting_areas_cycle
        FOREIGN KEY (organization_id, crop_cycle_id)
        REFERENCES tenant.field_crop_cycles (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_crop_cycle_planting_areas_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_crop_cycle_planting_areas_metadata CHECK (
        jsonb_typeof(source_metadata) = 'object'
    ),
    CONSTRAINT ck_crop_cycle_planting_areas_area CHECK (calculated_area_ha > 0),
    CONSTRAINT ck_crop_cycle_planting_areas_hash CHECK (
        geometry_hash ~ '^[0-9a-f]{64}$'
    )
);

CREATE INDEX ix_crop_cycle_planting_geometry
    ON spatial.crop_cycle_planting_areas USING GIST (geometry);

CREATE UNIQUE INDEX uq_crop_cycle_primary_area
    ON spatial.crop_cycle_planting_areas (organization_id, crop_cycle_id)
    WHERE is_primary;

CREATE TABLE catalog.stewardship_programs (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code                 VARCHAR(150) NOT NULL UNIQUE,
    crop_id              UUID NOT NULL,
    jurisdiction_code    VARCHAR(32),
    authority_level      shared.authority_level NOT NULL,
    publisher_company_id UUID,
    is_active            BOOLEAN NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_stewardship_programs_crop
        FOREIGN KEY (crop_id) REFERENCES catalog.crops (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_programs_jurisdiction
        FOREIGN KEY (jurisdiction_code) REFERENCES mipd.jurisdictions (code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_programs_publisher
        FOREIGN KEY (publisher_company_id) REFERENCES catalog.companies (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stewardship_programs_code CHECK (
        code ~ '^[A-Z0-9][A-Z0-9_.-]*$'
    )
);

CREATE TABLE catalog.stewardship_program_revisions (
    id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    stewardship_program_id UUID NOT NULL,
    revision_number        INTEGER NOT NULL,
    catalog_release_id     UUID,
    status                 shared.publication_status NOT NULL DEFAULT 'DRAFT',
    version_label          VARCHAR(100) NOT NULL,
    names_i18n             JSONB NOT NULL,
    descriptions_i18n      JSONB,
    source_document_id     UUID,
    valid_from             TIMESTAMPTZ,
    valid_until            TIMESTAMPTZ,
    content_hash_sha256    VARCHAR(64) NOT NULL,
    created_by             UUID,
    reviewed_by            UUID,
    published_by           UUID,
    reviewed_at            TIMESTAMPTZ,
    published_at           TIMESTAMPTZ,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_stewardship_revisions_program
        FOREIGN KEY (stewardship_program_id)
        REFERENCES catalog.stewardship_programs (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_revisions_release
        FOREIGN KEY (catalog_release_id)
        REFERENCES catalog.catalog_releases (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_revisions_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_revisions_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stewardship_revisions_reviewed_by
        FOREIGN KEY (reviewed_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stewardship_revisions_published_by
        FOREIGN KEY (published_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stewardship_revisions_number CHECK (revision_number > 0),
    CONSTRAINT ck_stewardship_revisions_names CHECK (
        shared.is_valid_i18n_text(names_i18n)
    ),
    CONSTRAINT ck_stewardship_revisions_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_stewardship_revisions_validity CHECK (
        valid_until IS NULL OR (
            valid_from IS NOT NULL AND valid_until > valid_from
        )
    ),
    CONSTRAINT ck_stewardship_revisions_hash CHECK (
        content_hash_sha256 ~ '^[0-9a-f]{64}$'
    ),
    CONSTRAINT uq_stewardship_revisions_number
        UNIQUE (stewardship_program_id, revision_number)
);

CREATE TABLE catalog.technology_stack_stewardship_programs (
    technology_stack_id    UUID NOT NULL,
    stewardship_program_id UUID NOT NULL,
    is_mandatory           BOOLEAN NOT NULL DEFAULT TRUE,
    source_document_id     UUID,
    valid_from             DATE,
    valid_until            DATE,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_stack_stewardship_programs
        PRIMARY KEY (technology_stack_id, stewardship_program_id),
    CONSTRAINT fk_stack_stewardship_stack
        FOREIGN KEY (technology_stack_id)
        REFERENCES catalog.technology_stacks (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stack_stewardship_program
        FOREIGN KEY (stewardship_program_id)
        REFERENCES catalog.stewardship_programs (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stack_stewardship_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stack_stewardship_dates CHECK (
        valid_until IS NULL OR (
            valid_from IS NOT NULL AND valid_until >= valid_from
        )
    )
);

CREATE TABLE catalog.stewardship_rules (
    id                             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    stewardship_program_revision_id UUID NOT NULL,
    rule_type                      catalog.stewardship_rule_type NOT NULL,
    rule_effect                    catalog.rule_effect NOT NULL DEFAULT 'RESTRICT',
    severity_rank                  SMALLINT NOT NULL DEFAULT 80,
    minimum_percentage             NUMERIC(7,4),
    maximum_distance_meters        NUMERIC(12,3),
    planting_date_tolerance_days   INTEGER,
    allowed_configurations         spatial.refuge_type[],
    same_crop_required             BOOLEAN,
    non_bt_required                BOOLEAN,
    separate_seed_lot_required     BOOLEAN,
    parameters                     JSONB NOT NULL DEFAULT '{}'::JSONB,
    message_i18n                   JSONB NOT NULL,
    source_document_id             UUID NOT NULL,
    created_at                     TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at                     TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_stewardship_rules_revision
        FOREIGN KEY (stewardship_program_revision_id)
        REFERENCES catalog.stewardship_program_revisions (id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stewardship_rules_source
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_stewardship_rules_severity CHECK (
        severity_rank BETWEEN 1 AND 100
    ),
    CONSTRAINT ck_stewardship_rules_percentage CHECK (
        minimum_percentage IS NULL OR minimum_percentage BETWEEN 0 AND 100
    ),
    CONSTRAINT ck_stewardship_rules_distance CHECK (
        maximum_distance_meters IS NULL OR maximum_distance_meters >= 0
    ),
    CONSTRAINT ck_stewardship_rules_planting CHECK (
        planting_date_tolerance_days IS NULL OR planting_date_tolerance_days >= 0
    ),
    CONSTRAINT ck_stewardship_rules_parameters CHECK (
        jsonb_typeof(parameters) = 'object'
    ),
    CONSTRAINT ck_stewardship_rules_message CHECK (
        shared.is_valid_i18n_text(message_i18n)
    )
);

CREATE TABLE tenant.field_stewardship_plans (
    organization_id                  UUID NOT NULL,
    id                               UUID NOT NULL DEFAULT gen_random_uuid(),
    crop_cycle_id                    UUID NOT NULL,
    technology_stack_id              UUID NOT NULL,
    stewardship_program_revision_id  UUID NOT NULL,
    status                           tenant.stewardship_plan_status
                                     NOT NULL DEFAULT 'DRAFT',
    submitted_at                     TIMESTAMPTZ,
    validated_at                     TIMESTAMPTZ,
    expires_at                       TIMESTAMPTZ,
    summary                          JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_by                       UUID,
    validated_by                     UUID,
    created_at                       TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at                       TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_field_stewardship_plans PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_stewardship_plans_cycle
        FOREIGN KEY (organization_id, crop_cycle_id)
        REFERENCES tenant.field_crop_cycles (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stewardship_plans_stack
        FOREIGN KEY (technology_stack_id)
        REFERENCES catalog.technology_stacks (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_plans_revision
        FOREIGN KEY (stewardship_program_revision_id)
        REFERENCES catalog.stewardship_program_revisions (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_stewardship_plans_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_stewardship_plans_validated_by
        FOREIGN KEY (validated_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stewardship_plans_summary CHECK (
        jsonb_typeof(summary) = 'object'
    ),
    CONSTRAINT ck_stewardship_plans_validation CHECK (
        status NOT IN ('COMPLIANT','NON_COMPLIANT')
        OR (validated_at IS NOT NULL AND validated_by IS NOT NULL)
    ),
    CONSTRAINT uq_stewardship_plan_cycle_program
        UNIQUE (
            organization_id, crop_cycle_id, stewardship_program_revision_id
        )
);

CREATE TABLE spatial.refuge_areas (
    organization_id       UUID NOT NULL,
    id                    UUID NOT NULL DEFAULT gen_random_uuid(),
    stewardship_plan_id   UUID NOT NULL,
    refuge_type           spatial.refuge_type NOT NULL,
    linked_crop_cycle_id  UUID,
    cultivar_id           UUID,
    technology_stack_id   UUID,
    planting_date         DATE,
    geometry              public.geometry(MultiPolygon, 4326) NOT NULL,
    source                spatial.geometry_source NOT NULL,
    declared_area_ha      NUMERIC(14,6),
    calculated_area_ha    NUMERIC(14,6) NOT NULL,
    geometry_hash         VARCHAR(64) NOT NULL,
    validation_status     spatial.spatial_validation_status
                          NOT NULL DEFAULT 'PENDING',
    notes_i18n            JSONB,
    created_by            UUID,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_refuge_areas PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_refuge_areas_plan
        FOREIGN KEY (organization_id, stewardship_plan_id)
        REFERENCES tenant.field_stewardship_plans (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_refuge_areas_linked_cycle
        FOREIGN KEY (organization_id, linked_crop_cycle_id)
        REFERENCES tenant.field_crop_cycles (organization_id, id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_refuge_areas_cultivar
        FOREIGN KEY (cultivar_id) REFERENCES catalog.cultivars (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_refuge_areas_stack
        FOREIGN KEY (technology_stack_id)
        REFERENCES catalog.technology_stacks (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_refuge_areas_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_refuge_areas_declared CHECK (
        declared_area_ha IS NULL OR declared_area_ha > 0
    ),
    CONSTRAINT ck_refuge_areas_calculated CHECK (calculated_area_ha > 0),
    CONSTRAINT ck_refuge_areas_hash CHECK (geometry_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_refuge_areas_notes CHECK (
        notes_i18n IS NULL OR shared.is_valid_i18n_text(notes_i18n)
    ),
    CONSTRAINT ck_refuge_areas_external_link CHECK (
        refuge_type <> 'EXTERNAL_LINKED_FIELD'
        OR linked_crop_cycle_id IS NOT NULL
    )
);

CREATE INDEX ix_refuge_areas_geometry
    ON spatial.refuge_areas USING GIST (geometry);

CREATE TABLE spatial.refuge_spatial_metrics (
    organization_id        UUID NOT NULL,
    id                     UUID NOT NULL DEFAULT gen_random_uuid(),
    stewardship_plan_id    UUID NOT NULL,
    planting_geometry_hash VARCHAR(64) NOT NULL,
    refuge_geometry_hash   VARCHAR(64) NOT NULL,
    bt_area_ha             NUMERIC(14,6) NOT NULL,
    refuge_area_ha         NUMERIC(14,6) NOT NULL,
    refuge_percentage      NUMERIC(8,4) NOT NULL,
    minimum_distance_m     NUMERIC(14,3),
    intersects_bt_area     BOOLEAN NOT NULL,
    status                 spatial.spatial_validation_status NOT NULL,
    details                JSONB NOT NULL DEFAULT '{}'::JSONB,
    calculated_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_refuge_spatial_metrics PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_refuge_metrics_plan
        FOREIGN KEY (organization_id, stewardship_plan_id)
        REFERENCES tenant.field_stewardship_plans (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_refuge_metrics_hashes CHECK (
        planting_geometry_hash ~ '^[0-9a-f]{64}$'
        AND refuge_geometry_hash ~ '^[0-9a-f]{64}$'
    ),
    CONSTRAINT ck_refuge_metrics_values CHECK (
        bt_area_ha > 0
        AND refuge_area_ha >= 0
        AND refuge_percentage BETWEEN 0 AND 100
        AND (minimum_distance_m IS NULL OR minimum_distance_m >= 0)
    ),
    CONSTRAINT ck_refuge_metrics_details CHECK (
        jsonb_typeof(details) = 'object'
    )
);

CREATE UNIQUE INDEX uq_refuge_metrics_input
    ON spatial.refuge_spatial_metrics (
        organization_id, stewardship_plan_id,
        planting_geometry_hash, refuge_geometry_hash
    );

CREATE OR REPLACE FUNCTION spatial.prepare_multipolygon_record()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.geometry := spatial.normalize_multipolygon(NEW.geometry);
    NEW.calculated_area_ha := spatial.area_hectares(NEW.geometry);
    NEW.geometry_hash := encode(
        digest(ST_AsEWKB(NEW.geometry), 'sha256'),
        'hex'
    );
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION spatial.assert_field_boundary_context()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, mipd, spatial, public
AS $$
DECLARE
    owner_id UUID;
BEGIN
    SELECT organization_id INTO owner_id
    FROM mipd.fields
    WHERE id = NEW.field_id;

    IF owner_id IS NULL OR owner_id <> NEW.organization_id THEN
        RAISE EXCEPTION 'Field boundary tenant mismatch'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

ALTER FUNCTION spatial.assert_field_boundary_context()
    OWNER TO agrisentry_admin;

CREATE OR REPLACE FUNCTION spatial.refresh_refuge_metrics(
    p_organization_id UUID,
    p_stewardship_plan_id UUID
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, shared, tenant, spatial, public
AS $$
DECLARE
    cycle_id UUID;
    planting_geometry public.geometry(MultiPolygon, 4326);
    refuge_geometry public.geometry(MultiPolygon, 4326);
    planting_hash VARCHAR(64);
    refuge_hash VARCHAR(64);
    bt_area NUMERIC;
    refuge_area NUMERIC;
    metric_id UUID := gen_random_uuid();
BEGIN
    IF NOT shared.tenant_matches(p_organization_id) THEN
        RAISE EXCEPTION 'Tenant context mismatch'
            USING ERRCODE = '42501';
    END IF;

    SELECT crop_cycle_id INTO cycle_id
    FROM tenant.field_stewardship_plans
    WHERE organization_id = p_organization_id
      AND id = p_stewardship_plan_id;

    SELECT
        spatial.normalize_multipolygon(ST_UnaryUnion(ST_Collect(geometry))),
        encode(digest(ST_AsEWKB(
            spatial.normalize_multipolygon(ST_UnaryUnion(ST_Collect(geometry)))
        ), 'sha256'), 'hex')
    INTO planting_geometry, planting_hash
    FROM spatial.crop_cycle_planting_areas
    WHERE organization_id = p_organization_id
      AND crop_cycle_id = cycle_id;

    SELECT
        spatial.normalize_multipolygon(ST_UnaryUnion(ST_Collect(geometry))),
        encode(digest(ST_AsEWKB(
            spatial.normalize_multipolygon(ST_UnaryUnion(ST_Collect(geometry)))
        ), 'sha256'), 'hex')
    INTO refuge_geometry, refuge_hash
    FROM spatial.refuge_areas
    WHERE organization_id = p_organization_id
      AND stewardship_plan_id = p_stewardship_plan_id;

    IF planting_geometry IS NULL OR refuge_geometry IS NULL THEN
        RAISE EXCEPTION 'Planting or refuge geometry is missing'
            USING ERRCODE = 'P0002';
    END IF;

    bt_area := spatial.area_hectares(planting_geometry);
    refuge_area := spatial.area_hectares(refuge_geometry);

    INSERT INTO spatial.refuge_spatial_metrics (
        organization_id, id, stewardship_plan_id,
        planting_geometry_hash, refuge_geometry_hash,
        bt_area_ha, refuge_area_ha, refuge_percentage,
        minimum_distance_m, intersects_bt_area, status, details
    )
    VALUES (
        p_organization_id, metric_id, p_stewardship_plan_id,
        planting_hash, refuge_hash,
        bt_area, refuge_area,
        round((refuge_area / NULLIF(bt_area + refuge_area, 0) * 100)::NUMERIC, 4),
        spatial.minimum_distance_meters(planting_geometry, refuge_geometry),
        ST_Intersects(planting_geometry, refuge_geometry),
        'VALID',
        jsonb_build_object(
            'formula', 'refuge/(bt+refuge)*100',
            'srid', 4326,
            'distance_model', 'spheroid'
        )
    )
    ON CONFLICT (
        organization_id, stewardship_plan_id,
        planting_geometry_hash, refuge_geometry_hash
    )
    DO UPDATE SET
        bt_area_ha = EXCLUDED.bt_area_ha,
        refuge_area_ha = EXCLUDED.refuge_area_ha,
        refuge_percentage = EXCLUDED.refuge_percentage,
        minimum_distance_m = EXCLUDED.minimum_distance_m,
        intersects_bt_area = EXCLUDED.intersects_bt_area,
        status = EXCLUDED.status,
        details = EXCLUDED.details,
        calculated_at = CURRENT_TIMESTAMP
    RETURNING id INTO metric_id;

    RETURN metric_id;
END;
$$;

ALTER FUNCTION spatial.refresh_refuge_metrics(UUID, UUID)
    OWNER TO agrisentry_admin;

CREATE TRIGGER trg_field_boundaries_context
BEFORE INSERT OR UPDATE OF organization_id, field_id
ON spatial.field_boundaries
FOR EACH ROW EXECUTE FUNCTION spatial.assert_field_boundary_context();

CREATE TRIGGER trg_field_boundaries_prepare
BEFORE INSERT OR UPDATE OF geometry
ON spatial.field_boundaries
FOR EACH ROW EXECUTE FUNCTION spatial.prepare_multipolygon_record();

CREATE TRIGGER trg_crop_cycle_areas_prepare
BEFORE INSERT OR UPDATE OF geometry
ON spatial.crop_cycle_planting_areas
FOR EACH ROW EXECUTE FUNCTION spatial.prepare_multipolygon_record();

CREATE TRIGGER trg_refuge_areas_prepare
BEFORE INSERT OR UPDATE OF geometry
ON spatial.refuge_areas
FOR EACH ROW EXECUTE FUNCTION spatial.prepare_multipolygon_record();

CREATE TRIGGER trg_crop_cycle_areas_updated_at
BEFORE UPDATE ON spatial.crop_cycle_planting_areas
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_refuge_areas_updated_at
BEFORE UPDATE ON spatial.refuge_areas
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_stewardship_programs_updated_at
BEFORE UPDATE ON catalog.stewardship_programs
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_stewardship_revisions_updated_at
BEFORE UPDATE ON catalog.stewardship_program_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_stewardship_rules_updated_at
BEFORE UPDATE ON catalog.stewardship_rules
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_stewardship_plans_updated_at
BEFORE UPDATE ON tenant.field_stewardship_plans
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_stewardship_revisions_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.stewardship_program_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();

CREATE TRIGGER trg_stewardship_revisions_immutable
BEFORE UPDATE OR DELETE ON catalog.stewardship_program_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

GRANT EXECUTE
    ON FUNCTION spatial.refresh_refuge_metrics(UUID, UUID)
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (version, description)
VALUES (
    '031_v2_spatial_stewardship_refuge',
    'Spatial field areas, versioned stewardship and refuge metrics'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
