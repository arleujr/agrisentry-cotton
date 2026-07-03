BEGIN;

CREATE TABLE catalog.active_ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    canonical_name VARCHAR(255) NOT NULL,
    cas_number VARCHAR(50),
    ingredient_kind catalog.ingredient_kind NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_active_ingredient_name CHECK (btrim(canonical_name) <> ''),
    CONSTRAINT ck_active_ingredient_cas CHECK (
        cas_number IS NULL OR cas_number ~ '^[0-9]{2,7}-[0-9]{2}-[0-9]$'
    )
);
CREATE UNIQUE INDEX uq_active_ingredient_name_ci
ON catalog.active_ingredients(lower(canonical_name));
CREATE UNIQUE INDEX uq_active_ingredient_cas
ON catalog.active_ingredients(cas_number) WHERE cas_number IS NOT NULL;

CREATE TABLE catalog.active_ingredient_revisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    active_ingredient_id UUID NOT NULL REFERENCES catalog.active_ingredients(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revision_number INTEGER NOT NULL,
    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    display_names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    chemical_group_i18n JSONB,
    source_document_id UUID REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    valid_from TIMESTAMPTZ,
    valid_until TIMESTAMPTZ,
    content_hash_sha256 VARCHAR(64) NOT NULL,
    created_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    published_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_ai_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_ai_revision_names CHECK (shared.is_valid_i18n_text(display_names_i18n)),
    CONSTRAINT ck_ai_revision_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_ai_revision_group CHECK (
        chemical_group_i18n IS NULL OR shared.is_valid_i18n_text(chemical_group_i18n)
    ),
    CONSTRAINT ck_ai_revision_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_ai_revision_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT uq_ai_revision UNIQUE (active_ingredient_id, revision_number),
    CONSTRAINT uq_ai_release UNIQUE (catalog_release_id, active_ingredient_id)
);

CREATE TABLE catalog.mode_of_action_systems (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(50) NOT NULL UNIQUE,
    names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_moa_system_code CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$'),
    CONSTRAINT ck_moa_system_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_moa_system_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
);

CREATE TABLE catalog.mode_of_action_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    system_id UUID NOT NULL REFERENCES catalog.mode_of_action_systems(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    group_code VARCHAR(50) NOT NULL,
    names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_moa_group_code CHECK (btrim(group_code) <> ''),
    CONSTRAINT ck_moa_group_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_moa_group_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT uq_moa_group UNIQUE (system_id, group_code)
);

CREATE TABLE catalog.active_ingredient_mode_of_action_groups (
    active_ingredient_id UUID NOT NULL REFERENCES catalog.active_ingredients(id) ON UPDATE CASCADE ON DELETE CASCADE,
    mode_of_action_group_id UUID NOT NULL REFERENCES catalog.mode_of_action_groups(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    source_document_id UUID REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(active_ingredient_id, mode_of_action_group_id)
);
CREATE UNIQUE INDEX uq_primary_moa
ON catalog.active_ingredient_mode_of_action_groups(active_ingredient_id)
WHERE is_primary;

CREATE TABLE catalog.trait_active_ingredient_compatibilities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    rule_key UUID NOT NULL DEFAULT gen_random_uuid(),
    revision_number INTEGER NOT NULL DEFAULT 1,
    supersedes_id UUID,    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    trait_id UUID NOT NULL REFERENCES catalog.biotech_traits(id) ON UPDATE CASCADE ON DELETE CASCADE,
    active_ingredient_id UUID NOT NULL REFERENCES catalog.active_ingredients(id) ON UPDATE CASCADE ON DELETE CASCADE,
    jurisdiction_code VARCHAR(32) REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    compatibility_status catalog.compatibility_status NOT NULL DEFAULT 'UNKNOWN',
    evidence_level SMALLINT,
    rationale_i18n JSONB,
    source_document_id UUID NOT NULL REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    valid_from TIMESTAMPTZ NOT NULL DEFAULT '-infinity',
    valid_until TIMESTAMPTZ,
    content_hash_sha256 VARCHAR(64) NOT NULL,
    created_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    published_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_trait_ai_supersedes
        FOREIGN KEY (supersedes_id) REFERENCES catalog.trait_active_ingredient_compatibilities(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_trait_ai_revision CHECK (revision_number > 0),
    CONSTRAINT ck_trait_ai_not_self CHECK (supersedes_id IS NULL OR supersedes_id <> id),
    CONSTRAINT uq_trait_ai_revision UNIQUE (rule_key, revision_number),
    CONSTRAINT uq_trait_ai_release UNIQUE (catalog_release_id, rule_key),
    CONSTRAINT ck_trait_ai_evidence CHECK (evidence_level IS NULL OR evidence_level BETWEEN 1 AND 5),
    CONSTRAINT ck_trait_ai_rationale CHECK (
        rationale_i18n IS NULL OR shared.is_valid_i18n_text(rationale_i18n)
    ),
    CONSTRAINT ck_trait_ai_validity CHECK (valid_until IS NULL OR valid_until > valid_from),
    CONSTRAINT ck_trait_ai_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
);
CREATE UNIQUE INDEX uq_trait_ai_scope
ON catalog.trait_active_ingredient_compatibilities(
    trait_id, active_ingredient_id, COALESCE(jurisdiction_code,''), valid_from
);

CREATE TABLE catalog.technology_stack_application_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    rule_key UUID NOT NULL DEFAULT gen_random_uuid(),
    revision_number INTEGER NOT NULL DEFAULT 1,
    supersedes_id UUID,    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    technology_stack_id UUID NOT NULL REFERENCES catalog.technology_stacks(id) ON UPDATE CASCADE ON DELETE CASCADE,
    active_ingredient_id UUID NOT NULL REFERENCES catalog.active_ingredients(id) ON UPDATE CASCADE ON DELETE CASCADE,
    crop_id UUID NOT NULL REFERENCES catalog.crops(id) ON UPDATE CASCADE ON DELETE CASCADE,
    jurisdiction_code VARCHAR(32) REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    rule_effect catalog.rule_effect NOT NULL,
    application_mode catalog.application_mode NOT NULL,
    start_stage_id UUID REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    end_stage_id UUID REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    dae_start INTEGER,
    dae_end INTEGER,
    requires_shield BOOLEAN NOT NULL DEFAULT FALSE,
    requires_directed_spray BOOLEAN NOT NULL DEFAULT FALSE,
    allows_crop_contact BOOLEAN,
    maximum_applications SMALLINT,
    minimum_interval_days SMALLINT,
    conditions_i18n JSONB,
    warnings_i18n JSONB,
    source_document_id UUID NOT NULL REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    valid_from TIMESTAMPTZ NOT NULL DEFAULT '-infinity',
    valid_until TIMESTAMPTZ,
    content_hash_sha256 VARCHAR(64) NOT NULL,
    created_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    published_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_stack_rule_supersedes
        FOREIGN KEY (supersedes_id) REFERENCES catalog.technology_stack_application_rules(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stack_rule_revision CHECK (revision_number > 0),
    CONSTRAINT ck_stack_rule_not_self CHECK (supersedes_id IS NULL OR supersedes_id <> id),
    CONSTRAINT uq_stack_rule_revision UNIQUE (rule_key, revision_number),
    CONSTRAINT uq_stack_rule_release UNIQUE (catalog_release_id, rule_key),
    CONSTRAINT ck_stack_rule_boundary CHECK (
        start_stage_id IS NOT NULL OR end_stage_id IS NOT NULL
        OR dae_start IS NOT NULL OR dae_end IS NOT NULL
    ),
    CONSTRAINT ck_stack_rule_dae CHECK (
        (dae_start IS NULL OR dae_start >= 0)
        AND (dae_end IS NULL OR dae_end >= 0)
        AND (dae_start IS NULL OR dae_end IS NULL OR dae_end >= dae_start)
    ),
    CONSTRAINT ck_stack_rule_apps CHECK (maximum_applications IS NULL OR maximum_applications > 0),
    CONSTRAINT ck_stack_rule_interval CHECK (minimum_interval_days IS NULL OR minimum_interval_days >= 0),
    CONSTRAINT ck_stack_rule_conditions CHECK (
        conditions_i18n IS NULL OR shared.is_valid_i18n_text(conditions_i18n)
    ),
    CONSTRAINT ck_stack_rule_warnings CHECK (
        warnings_i18n IS NULL OR shared.is_valid_i18n_text(warnings_i18n)
    ),
    CONSTRAINT ck_stack_rule_validity CHECK (valid_until IS NULL OR valid_until > valid_from),
    CONSTRAINT ck_stack_rule_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
);
CREATE INDEX ix_stack_rules_lookup
ON catalog.technology_stack_application_rules(
    technology_stack_id, active_ingredient_id, crop_id, application_mode, status
);

CREATE TABLE catalog.technology_stack_target_protection_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    rule_key UUID NOT NULL DEFAULT gen_random_uuid(),
    revision_number INTEGER NOT NULL DEFAULT 1,
    supersedes_id UUID,    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    technology_stack_id UUID NOT NULL REFERENCES catalog.technology_stacks(id) ON UPDATE CASCADE ON DELETE CASCADE,
    target_crop_relation_id UUID NOT NULL REFERENCES agronomy.target_crop_relations(id) ON UPDATE CASCADE ON DELETE CASCADE,
    protection_level catalog.protection_level NOT NULL DEFAULT 'UNKNOWN',
    monitoring_required BOOLEAN NOT NULL DEFAULT TRUE,
    adjusts_action_threshold BOOLEAN NOT NULL DEFAULT FALSE,
    threshold_rule_id UUID REFERENCES agronomy.threshold_rules(id) ON UPDATE CASCADE ON DELETE SET NULL,
    regional_notes_i18n JSONB,
    source_document_id UUID NOT NULL REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    valid_from TIMESTAMPTZ NOT NULL DEFAULT '-infinity',
    valid_until TIMESTAMPTZ,
    content_hash_sha256 VARCHAR(64) NOT NULL,
    created_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    published_by UUID REFERENCES mipd.users(id) ON UPDATE CASCADE ON DELETE SET NULL,
    reviewed_at TIMESTAMPTZ,
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_stack_protection_supersedes
        FOREIGN KEY (supersedes_id) REFERENCES catalog.technology_stack_target_protection_profiles(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_stack_protection_revision CHECK (revision_number > 0),
    CONSTRAINT ck_stack_protection_not_self CHECK (supersedes_id IS NULL OR supersedes_id <> id),
    CONSTRAINT uq_stack_protection_revision UNIQUE (rule_key, revision_number),
    CONSTRAINT uq_stack_protection_release UNIQUE (catalog_release_id, rule_key),
    CONSTRAINT ck_stack_protection_notes CHECK (
        regional_notes_i18n IS NULL OR shared.is_valid_i18n_text(regional_notes_i18n)
    ),
    CONSTRAINT ck_stack_protection_validity CHECK (valid_until IS NULL OR valid_until > valid_from),
    CONSTRAINT ck_stack_protection_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
);
CREATE UNIQUE INDEX uq_stack_protection_scope
ON catalog.technology_stack_target_protection_profiles(
    technology_stack_id, target_crop_relation_id, valid_from
);

CREATE VIEW catalog.current_companies WITH (security_barrier = TRUE) AS
SELECT c.id,c.canonical_name,c.country_code,c.website_url,
       r.trade_names_i18n,r.descriptions_i18n,rel.version AS catalog_version
FROM catalog.companies c
JOIN catalog.company_revisions r ON r.company_id = c.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE c.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW catalog.current_crops WITH (security_barrier = TRUE) AS
SELECT c.id,c.code,c.scientific_name,r.names_i18n,r.descriptions_i18n,
       rel.version AS catalog_version
FROM catalog.crops c
JOIN catalog.crop_revisions r ON r.crop_id = c.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE c.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW catalog.current_cultivars WITH (security_barrier = TRUE) AS
SELECT c.id,c.crop_id,c.canonical_denomination,c.internal_code,
       r.maturity_group,r.cycle_days_min,r.cycle_days_max,
       r.descriptions_i18n,r.plant_architecture_i18n,r.growth_habit_i18n,
       r.agronomic_profile,r.fiber_profile,rel.version AS catalog_version
FROM catalog.cultivars c
JOIN catalog.cultivar_revisions r ON r.cultivar_id = c.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE c.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW catalog.current_technology_stacks WITH (security_barrier = TRUE) AS
SELECT s.id,s.code,s.owner_company_id,r.names_i18n,r.descriptions_i18n,
       r.stewardship_summary_i18n,rel.version AS catalog_version
FROM catalog.technology_stacks s
JOIN catalog.technology_stack_revisions r ON r.technology_stack_id = s.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE s.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW agronomy.current_biological_targets WITH (security_barrier = TRUE) AS
SELECT t.id,t.category,t.scientific_name,t.canonical_code,t.parent_target_id,
       r.common_names_i18n,r.descriptions_i18n,r.identification_i18n,
       r.symptoms_i18n,r.damage_i18n,r.lifecycle_i18n,r.taxonomy_metadata,
       rel.version AS catalog_version
FROM agronomy.biological_targets t
JOIN agronomy.biological_target_revisions r ON r.biological_target_id = t.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE t.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW catalog.current_active_ingredients WITH (security_barrier = TRUE) AS
SELECT i.id,i.canonical_name,i.cas_number,i.ingredient_kind,
       r.display_names_i18n,r.descriptions_i18n,r.chemical_group_i18n,
       rel.version AS catalog_version
FROM catalog.active_ingredients i
JOIN catalog.active_ingredient_revisions r ON r.active_ingredient_id = i.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE i.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);


CREATE VIEW catalog.current_biotech_traits WITH (security_barrier = TRUE) AS
SELECT t.id,t.code,t.category,r.names_i18n,r.descriptions_i18n,
       r.phenotype_i18n,rel.version AS catalog_version
FROM catalog.biotech_traits t
JOIN catalog.biotech_trait_revisions r ON r.trait_id = t.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE t.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW catalog.current_biotech_events WITH (security_barrier = TRUE) AS
SELECT e.id,e.event_code,e.event_type,r.names_i18n,r.descriptions_i18n,
       r.donor_organisms,r.regulatory_metadata,rel.version AS catalog_version
FROM catalog.biotech_events e
JOIN catalog.biotech_event_revisions r ON r.event_id = e.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE e.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW agronomy.current_crop_stages WITH (security_barrier = TRUE) AS
SELECT s.id,s.crop_id,s.code,s.display_order,r.names_i18n,r.descriptions_i18n,
       r.dae_start,r.dae_end,rel.version AS catalog_version
FROM agronomy.crop_stages s
JOIN agronomy.crop_stage_revisions r ON r.crop_stage_id = s.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE s.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW agronomy.current_sampling_methods WITH (security_barrier = TRUE) AS
SELECT s.id,s.code,r.names_i18n,r.instructions_i18n,r.default_sample_size,
       r.equipment_i18n,rel.version AS catalog_version
FROM agronomy.sampling_methods s
JOIN agronomy.sampling_method_revisions r ON r.sampling_method_id = s.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE s.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE VIEW agronomy.current_control_actions WITH (security_barrier = TRUE) AS
SELECT a.id,a.control_method_id,a.code,r.names_i18n,r.descriptions_i18n,
       r.instructions_i18n,rel.version AS catalog_version
FROM agronomy.control_actions a
JOIN agronomy.control_action_revisions r ON r.control_action_id = a.id
JOIN catalog.published_catalogs p ON p.release_id = r.catalog_release_id
JOIN catalog.catalog_releases rel ON rel.id = p.release_id
WHERE a.is_active
  AND r.status = 'PUBLISHED'
  AND (r.valid_from IS NULL OR r.valid_from <= CURRENT_TIMESTAMP)
  AND (r.valid_until IS NULL OR r.valid_until > CURRENT_TIMESTAMP);

CREATE TRIGGER trg_active_ingredients_updated_at BEFORE UPDATE ON catalog.active_ingredients
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_ai_revisions_updated_at BEFORE UPDATE ON catalog.active_ingredient_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_moa_systems_updated_at BEFORE UPDATE ON catalog.mode_of_action_systems
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_moa_groups_updated_at BEFORE UPDATE ON catalog.mode_of_action_groups
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_trait_ai_updated_at BEFORE UPDATE ON catalog.trait_active_ingredient_compatibilities
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_trait_ai_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.trait_active_ingredient_compatibilities
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_trait_ai_immutable
BEFORE UPDATE OR DELETE ON catalog.trait_active_ingredient_compatibilities
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();
CREATE TRIGGER trg_stack_rules_updated_at BEFORE UPDATE ON catalog.technology_stack_application_rules
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_stack_rules_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.technology_stack_application_rules
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_stack_rules_immutable
BEFORE UPDATE OR DELETE ON catalog.technology_stack_application_rules
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();
CREATE TRIGGER trg_stack_protection_updated_at BEFORE UPDATE ON catalog.technology_stack_target_protection_profiles
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_stack_protection_publication_metadata
BEFORE INSERT OR UPDATE ON catalog.technology_stack_target_protection_profiles
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_stack_protection_immutable
BEFORE UPDATE OR DELETE ON catalog.technology_stack_target_protection_profiles
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_ai_revision_metadata
BEFORE INSERT OR UPDATE ON catalog.active_ingredient_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_ai_revision_immutable
BEFORE UPDATE OR DELETE ON catalog.active_ingredient_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

GRANT SELECT ON catalog.active_ingredients,catalog.active_ingredient_revisions,
    catalog.mode_of_action_systems,catalog.mode_of_action_groups,
    catalog.active_ingredient_mode_of_action_groups,
    catalog.trait_active_ingredient_compatibilities,
    catalog.technology_stack_application_rules,
    catalog.technology_stack_target_protection_profiles,
    catalog.current_companies,catalog.current_crops,catalog.current_cultivars,
    catalog.current_technology_stacks,catalog.current_active_ingredients,
    catalog.current_biotech_traits,catalog.current_biotech_events,
    agronomy.current_biological_targets,agronomy.current_crop_stages,
    agronomy.current_sampling_methods,agronomy.current_control_actions
TO agrisentry_runtime, agrisentry_worker;

GRANT SELECT,INSERT,UPDATE,DELETE ON catalog.active_ingredients,
    catalog.active_ingredient_revisions,catalog.mode_of_action_systems,
    catalog.mode_of_action_groups,catalog.active_ingredient_mode_of_action_groups,
    catalog.trait_active_ingredient_compatibilities,
    catalog.technology_stack_application_rules,
    catalog.technology_stack_target_protection_profiles
TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations(version, description)
VALUES (
    '023_v2_compatibility_rules_and_current_views',
    'Active ingredients, mode-of-action systems, genetic compatibility and current views'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
