BEGIN;

DO $types$
BEGIN
    IF to_regtype('integration.legacy_mapping_status') IS NULL THEN
        EXECUTE $ddl$CREATE TYPE integration.legacy_mapping_status AS ENUM (
            'PENDING_REVIEW','MAPPED','REJECTED','DUPLICATE'
        )$ddl$;
    END IF;
END;
$types$;

CREATE TABLE integration.legacy_entity_mappings (
    source_schema NAME NOT NULL,
    source_table NAME NOT NULL,
    source_id UUID NOT NULL,
    target_schema NAME,
    target_table NAME,
    target_id UUID,
    status integration.legacy_mapping_status NOT NULL DEFAULT 'PENDING_REVIEW',
    notes TEXT,
    reviewed_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(source_schema, source_table, source_id),
    CONSTRAINT ck_legacy_mapping_target CHECK (
        (status = 'MAPPED' AND target_schema IS NOT NULL AND target_table IS NOT NULL
         AND target_id IS NOT NULL AND reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
        OR status <> 'MAPPED'
    )
);

CREATE VIEW integration.v1_weed_candidates WITH (security_barrier = TRUE) AS
SELECT w.id AS source_id,w.scientific_name,w.common_names_i18n,
       w.descriptions_i18n,w.growth_class,w.eppo_code,
       m.status AS mapping_status,m.target_id
FROM mipd.weed_species w
LEFT JOIN integration.legacy_entity_mappings m
  ON m.source_schema='mipd' AND m.source_table='weed_species' AND m.source_id=w.id;

CREATE VIEW integration.v1_active_ingredient_candidates WITH (security_barrier = TRUE) AS
SELECT i.id AS source_id,i.canonical_name,i.display_names_i18n,
       i.descriptions_i18n,i.cas_number,m.status AS mapping_status,m.target_id
FROM mipd.active_ingredients i
LEFT JOIN integration.legacy_entity_mappings m
  ON m.source_schema='mipd' AND m.source_table='active_ingredients' AND m.source_id=i.id;

CREATE VIEW integration.v1_crop_stage_candidates WITH (security_barrier = TRUE) AS
SELECT s.id AS source_id,s.jurisdiction_code,s.crop_code,s.stage_code,
       s.names_i18n,s.descriptions_i18n,s.dae_start,s.dae_end,s.display_order,
       m.status AS mapping_status,m.target_id
FROM mipd.crop_stages s
LEFT JOIN integration.legacy_entity_mappings m
  ON m.source_schema='mipd' AND m.source_table='crop_stages' AND m.source_id=s.id;

CREATE TRIGGER trg_legacy_mappings_updated_at
BEFORE UPDATE ON integration.legacy_entity_mappings
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

GRANT SELECT ON integration.v1_weed_candidates,
    integration.v1_active_ingredient_candidates,
    integration.v1_crop_stage_candidates
TO agrisentry_runtime,agrisentry_worker,agrisentry_catalog_editor,agrisentry_admin;

GRANT SELECT,INSERT,UPDATE,DELETE ON integration.legacy_entity_mappings
TO agrisentry_catalog_editor,agrisentry_admin;

INSERT INTO audit.schema_migrations(version, description)
VALUES (
    '024_v2_legacy_catalog_candidates',
    'V1 records exposed as curation candidates with explicit mapping ledger'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
