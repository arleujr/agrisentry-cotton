-- AgriSentry - Cotton
-- V2 Part 4A.1 / Migration 032
-- Stewardship evidence, forced RLS, grants and read models

BEGIN;

DO $types$
BEGIN
    IF to_regtype('tenant.evidence_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE tenant.evidence_type AS ENUM (
                'GEOMETRY','DOCUMENT','PHOTO','SEED_LOT','PLANTING_RECORD',
                'SCOUTING_RECORD','DECLARATION','OTHER'
            )
        $ddl$;
    END IF;
END;
$types$;

CREATE TABLE tenant.stewardship_evidence (
    organization_id      UUID NOT NULL,
    id                   UUID NOT NULL DEFAULT gen_random_uuid(),
    stewardship_plan_id  UUID NOT NULL,
    evidence_type        tenant.evidence_type NOT NULL,
    title_i18n           JSONB,
    storage_key          TEXT,
    external_reference   TEXT,
    metadata             JSONB NOT NULL DEFAULT '{}'::JSONB,
    occurred_at          TIMESTAMPTZ,
    created_by           UUID,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_stewardship_evidence PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_stewardship_evidence_plan
        FOREIGN KEY (organization_id, stewardship_plan_id)
        REFERENCES tenant.field_stewardship_plans (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stewardship_evidence_created_by
        FOREIGN KEY (created_by) REFERENCES mipd.users (id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stewardship_evidence_reference CHECK (
        storage_key IS NOT NULL
        OR external_reference IS NOT NULL
        OR evidence_type IN ('DECLARATION','GEOMETRY')
    ),
    CONSTRAINT ck_stewardship_evidence_title CHECK (
        title_i18n IS NULL OR shared.is_valid_i18n_text(title_i18n)
    ),
    CONSTRAINT ck_stewardship_evidence_metadata CHECK (
        jsonb_typeof(metadata) = 'object'
    )
);

CREATE TABLE tenant.stewardship_validation_results (
    organization_id      UUID NOT NULL,
    id                   UUID NOT NULL DEFAULT gen_random_uuid(),
    stewardship_plan_id  UUID NOT NULL,
    stewardship_rule_id  UUID NOT NULL,
    status               spatial.spatial_validation_status NOT NULL,
    passed               BOOLEAN,
    measured_value       JSONB,
    expected_value       JSONB,
    message_i18n         JSONB NOT NULL,
    evidence_ids         UUID[] NOT NULL DEFAULT ARRAY[]::UUID[],
    calculated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_stewardship_validation_results
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_stewardship_validation_plan
        FOREIGN KEY (organization_id, stewardship_plan_id)
        REFERENCES tenant.field_stewardship_plans (organization_id, id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_stewardship_validation_rule
        FOREIGN KEY (stewardship_rule_id)
        REFERENCES catalog.stewardship_rules (id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_stewardship_validation_measured CHECK (
        measured_value IS NULL
        OR jsonb_typeof(measured_value) IN (
            'object','array','number','string','boolean'
        )
    ),
    CONSTRAINT ck_stewardship_validation_expected CHECK (
        expected_value IS NULL
        OR jsonb_typeof(expected_value) IN (
            'object','array','number','string','boolean'
        )
    ),
    CONSTRAINT ck_stewardship_validation_message CHECK (
        shared.is_valid_i18n_text(message_i18n)
    ),
    CONSTRAINT ck_stewardship_validation_evidence CHECK (
        array_position(evidence_ids, NULL) IS NULL
    )
);

-- -------------------------------------------------------------------------
-- Forced RLS
-- -------------------------------------------------------------------------

ALTER TABLE tenant.field_crop_cycles ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.field_crop_cycles FORCE ROW LEVEL SECURITY;
ALTER TABLE tenant.scouting_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.scouting_sessions FORCE ROW LEVEL SECURITY;
ALTER TABLE tenant.scouting_observations ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.scouting_observations FORCE ROW LEVEL SECURITY;
ALTER TABLE tenant.observation_measurements ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.observation_measurements FORCE ROW LEVEL SECURITY;
ALTER TABLE tenant.field_stewardship_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.field_stewardship_plans FORCE ROW LEVEL SECURITY;
ALTER TABLE tenant.stewardship_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.stewardship_evidence FORCE ROW LEVEL SECURITY;
ALTER TABLE tenant.stewardship_validation_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.stewardship_validation_results FORCE ROW LEVEL SECURITY;

ALTER TABLE spatial.field_boundaries ENABLE ROW LEVEL SECURITY;
ALTER TABLE spatial.field_boundaries FORCE ROW LEVEL SECURITY;
ALTER TABLE spatial.crop_cycle_planting_areas ENABLE ROW LEVEL SECURITY;
ALTER TABLE spatial.crop_cycle_planting_areas FORCE ROW LEVEL SECURITY;
ALTER TABLE spatial.refuge_areas ENABLE ROW LEVEL SECURITY;
ALTER TABLE spatial.refuge_areas FORCE ROW LEVEL SECURITY;
ALTER TABLE spatial.refuge_spatial_metrics ENABLE ROW LEVEL SECURITY;
ALTER TABLE spatial.refuge_spatial_metrics FORCE ROW LEVEL SECURITY;

-- Runtime
CREATE POLICY field_crop_cycles_runtime
ON tenant.field_crop_cycles
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY scouting_sessions_runtime
ON tenant.scouting_sessions
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY scouting_observations_runtime
ON tenant.scouting_observations
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY observation_measurements_runtime
ON tenant.observation_measurements
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY stewardship_plans_runtime
ON tenant.field_stewardship_plans
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY stewardship_evidence_runtime
ON tenant.stewardship_evidence
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY stewardship_validation_runtime
ON tenant.stewardship_validation_results
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY field_boundaries_runtime
ON spatial.field_boundaries
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY planting_areas_runtime
ON spatial.crop_cycle_planting_areas
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY refuge_areas_runtime
ON spatial.refuge_areas
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY refuge_metrics_runtime
ON spatial.refuge_spatial_metrics
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

-- Worker/admin
DO $policies$
DECLARE
    target REGCLASS;
    table_name TEXT;
BEGIN
    FOREACH table_name IN ARRAY ARRAY[
        'tenant.field_crop_cycles',
        'tenant.scouting_sessions',
        'tenant.scouting_observations',
        'tenant.observation_measurements',
        'tenant.field_stewardship_plans',
        'tenant.stewardship_evidence',
        'tenant.stewardship_validation_results',
        'spatial.field_boundaries',
        'spatial.crop_cycle_planting_areas',
        'spatial.refuge_areas',
        'spatial.refuge_spatial_metrics'
    ]
    LOOP
        target := table_name::REGCLASS;

        EXECUTE format(
            'CREATE POLICY %I ON %s FOR ALL TO agrisentry_worker USING (TRUE) WITH CHECK (TRUE)',
            replace(table_name, '.', '_') || '_worker',
            target
        );

        EXECUTE format(
            'CREATE POLICY %I ON %s FOR ALL TO agrisentry_admin USING (TRUE) WITH CHECK (TRUE)',
            replace(table_name, '.', '_') || '_admin',
            target
        );
    END LOOP;
END;
$policies$;

-- -------------------------------------------------------------------------
-- Least privilege
-- -------------------------------------------------------------------------

GRANT SELECT, INSERT, UPDATE, DELETE
    ON tenant.field_crop_cycles,
       tenant.scouting_sessions,
       tenant.scouting_observations,
       tenant.observation_measurements,
       tenant.field_stewardship_plans,
       tenant.stewardship_evidence,
       spatial.field_boundaries,
       spatial.crop_cycle_planting_areas,
       spatial.refuge_areas
    TO agrisentry_runtime;

GRANT SELECT
    ON tenant.stewardship_validation_results,
       spatial.refuge_spatial_metrics
    TO agrisentry_runtime;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON tenant.field_crop_cycles,
       tenant.scouting_sessions,
       tenant.scouting_observations,
       tenant.observation_measurements,
       tenant.field_stewardship_plans,
       tenant.stewardship_evidence,
       tenant.stewardship_validation_results,
       spatial.field_boundaries,
       spatial.crop_cycle_planting_areas,
       spatial.refuge_areas,
       spatial.refuge_spatial_metrics
    TO agrisentry_worker, agrisentry_admin;

GRANT SELECT
    ON catalog.stewardship_programs,
       catalog.stewardship_program_revisions,
       catalog.technology_stack_stewardship_programs,
       catalog.stewardship_rules
    TO agrisentry_runtime, agrisentry_worker;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON catalog.stewardship_programs,
       catalog.stewardship_program_revisions,
       catalog.technology_stack_stewardship_programs,
       catalog.stewardship_rules
    TO agrisentry_catalog_editor, agrisentry_admin;

-- -------------------------------------------------------------------------
-- Read models
-- -------------------------------------------------------------------------

CREATE VIEW tenant.current_crop_cycles
WITH (security_barrier = TRUE)
AS
SELECT
    cycle.organization_id,
    cycle.id,
    cycle.field_id,
    cycle.crop_id,
    cycle.cultivar_id,
    cycle.technology_stack_id,
    cycle.season_code,
    cycle.status,
    cycle.planting_date,
    cycle.emergence_at,
    cycle.harvest_date,
    cycle.timezone,
    cycle.cultivar_verification,
    cycle.stack_verification,
    CASE
        WHEN cycle.emergence_at IS NULL THEN NULL
        ELSE CURRENT_DATE
             - (cycle.emergence_at AT TIME ZONE cycle.timezone)::DATE
    END AS dae
FROM tenant.field_crop_cycles AS cycle
WHERE shared.tenant_matches(cycle.organization_id)
  AND cycle.status IN ('PLANNED','ACTIVE','HARVESTED');

CREATE VIEW tenant.stewardship_status_view
WITH (security_barrier = TRUE)
AS
SELECT
    plan.organization_id,
    plan.id AS stewardship_plan_id,
    plan.crop_cycle_id,
    plan.technology_stack_id,
    plan.status,
    latest.refuge_percentage,
    latest.minimum_distance_m,
    latest.status AS spatial_status,
    latest.calculated_at
FROM tenant.field_stewardship_plans AS plan
LEFT JOIN LATERAL (
    SELECT metric.*
    FROM spatial.refuge_spatial_metrics AS metric
    WHERE metric.organization_id = plan.organization_id
      AND metric.stewardship_plan_id = plan.id
    ORDER BY metric.calculated_at DESC
    LIMIT 1
) AS latest ON TRUE
WHERE shared.tenant_matches(plan.organization_id);

GRANT SELECT
    ON tenant.current_crop_cycles,
       tenant.stewardship_status_view
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (version, description)
VALUES (
    '032_v2_operational_spatial_rls_views',
    'Stewardship evidence, forced RLS, grants and operational read models'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
