BEGIN;

CREATE TABLE agronomy.crop_stages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_id UUID NOT NULL REFERENCES catalog.crops(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    code VARCHAR(50) NOT NULL,
    display_order INTEGER NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_crop_stages_code CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$'),
    CONSTRAINT ck_crop_stages_order CHECK (display_order > 0),
    CONSTRAINT uq_crop_stages_code UNIQUE (crop_id, code),
    CONSTRAINT uq_crop_stages_order UNIQUE (crop_id, display_order)
);

CREATE TABLE agronomy.crop_stage_revisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_stage_id UUID NOT NULL REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revision_number INTEGER NOT NULL,
    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    dae_start INTEGER,
    dae_end INTEGER,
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
    CONSTRAINT ck_crop_stage_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_crop_stage_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_crop_stage_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_crop_stage_dae CHECK (
        (dae_start IS NULL OR dae_start >= 0)
        AND (dae_end IS NULL OR dae_end >= 0)
        AND (dae_start IS NULL OR dae_end IS NULL OR dae_end >= dae_start)
    ),
    CONSTRAINT ck_crop_stage_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_crop_stage_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT uq_crop_stage_revision UNIQUE (crop_stage_id, revision_number),
    CONSTRAINT uq_crop_stage_release UNIQUE (catalog_release_id, crop_stage_id)
);

CREATE TABLE agronomy.biological_targets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category agronomy.target_category NOT NULL,
    scientific_name VARCHAR(255),
    canonical_code VARCHAR(100),
    parent_target_id UUID REFERENCES agronomy.biological_targets(id) ON UPDATE CASCADE ON DELETE SET NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_target_identity CHECK (scientific_name IS NOT NULL OR canonical_code IS NOT NULL),
    CONSTRAINT ck_target_name CHECK (scientific_name IS NULL OR btrim(scientific_name) <> ''),
    CONSTRAINT ck_target_code CHECK (
        canonical_code IS NULL OR canonical_code ~ '^[A-Z0-9][A-Z0-9_.-]*$'
    ),
    CONSTRAINT ck_target_parent CHECK (parent_target_id IS NULL OR parent_target_id <> id)
);

CREATE UNIQUE INDEX uq_target_scientific_name
ON agronomy.biological_targets(lower(scientific_name))
WHERE scientific_name IS NOT NULL;

CREATE UNIQUE INDEX uq_target_code
ON agronomy.biological_targets(canonical_code)
WHERE canonical_code IS NOT NULL;

CREATE TABLE agronomy.biological_target_revisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    biological_target_id UUID NOT NULL REFERENCES agronomy.biological_targets(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revision_number INTEGER NOT NULL,
    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    common_names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    identification_i18n JSONB,
    symptoms_i18n JSONB,
    damage_i18n JSONB,
    lifecycle_i18n JSONB,
    taxonomy_metadata JSONB NOT NULL DEFAULT '{}'::JSONB,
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
    CONSTRAINT ck_target_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_target_names CHECK (shared.is_valid_i18n_text(common_names_i18n)),
    CONSTRAINT ck_target_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    ),
    CONSTRAINT ck_target_identification CHECK (
        identification_i18n IS NULL OR shared.is_valid_i18n_text(identification_i18n)
    ),
    CONSTRAINT ck_target_symptoms CHECK (
        symptoms_i18n IS NULL OR shared.is_valid_i18n_text(symptoms_i18n)
    ),
    CONSTRAINT ck_target_damage CHECK (
        damage_i18n IS NULL OR shared.is_valid_i18n_text(damage_i18n)
    ),
    CONSTRAINT ck_target_lifecycle CHECK (
        lifecycle_i18n IS NULL OR shared.is_valid_i18n_text(lifecycle_i18n)
    ),
    CONSTRAINT ck_target_taxonomy CHECK (jsonb_typeof(taxonomy_metadata) = 'object'),
    CONSTRAINT ck_target_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_target_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT uq_target_revision UNIQUE (biological_target_id, revision_number),
    CONSTRAINT uq_target_release UNIQUE (catalog_release_id, biological_target_id)
);

CREATE TABLE agronomy.target_crop_relations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    biological_target_id UUID NOT NULL REFERENCES agronomy.biological_targets(id) ON UPDATE CASCADE ON DELETE CASCADE,
    crop_id UUID NOT NULL REFERENCES catalog.crops(id) ON UPDATE CASCADE ON DELETE CASCADE,
    jurisdiction_code VARCHAR(32) REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    is_host BOOLEAN NOT NULL DEFAULT TRUE,
    importance_rank SMALLINT,
    source_document_id UUID REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    valid_from DATE NOT NULL DEFAULT DATE '0001-01-01',
    valid_until DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_target_crop_rank CHECK (importance_rank IS NULL OR importance_rank BETWEEN 1 AND 100),
    CONSTRAINT ck_target_crop_dates CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE UNIQUE INDEX uq_target_crop_scope
ON agronomy.target_crop_relations(
    biological_target_id, crop_id, COALESCE(jurisdiction_code,''), valid_from
);

CREATE TABLE agronomy.target_stage_windows (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    target_crop_relation_id UUID NOT NULL REFERENCES agronomy.target_crop_relations(id) ON UPDATE CASCADE ON DELETE CASCADE,
    window_type agronomy.target_window_type NOT NULL,
    start_stage_id UUID REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    end_stage_id UUID REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    dae_start INTEGER,
    dae_end INTEGER,
    importance_level SMALLINT,
    notes_i18n JSONB,
    source_document_id UUID REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    valid_from DATE NOT NULL DEFAULT DATE '0001-01-01',
    valid_until DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_target_window_boundary CHECK (
        start_stage_id IS NOT NULL OR end_stage_id IS NOT NULL
        OR dae_start IS NOT NULL OR dae_end IS NOT NULL
    ),
    CONSTRAINT ck_target_window_dae CHECK (
        (dae_start IS NULL OR dae_start >= 0)
        AND (dae_end IS NULL OR dae_end >= 0)
        AND (dae_start IS NULL OR dae_end IS NULL OR dae_end >= dae_start)
    ),
    CONSTRAINT ck_target_window_importance CHECK (
        importance_level IS NULL OR importance_level BETWEEN 1 AND 5
    ),
    CONSTRAINT ck_target_window_notes CHECK (
        notes_i18n IS NULL OR shared.is_valid_i18n_text(notes_i18n)
    ),
    CONSTRAINT ck_target_window_dates CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE INDEX ix_target_window_timeline
ON agronomy.target_stage_windows(target_crop_relation_id, window_type, dae_start, dae_end);

CREATE TABLE agronomy.sampling_methods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(100) NOT NULL UNIQUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_sampling_method_code CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$')
);

CREATE TABLE agronomy.sampling_method_revisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    sampling_method_id UUID NOT NULL REFERENCES agronomy.sampling_methods(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revision_number INTEGER NOT NULL,
    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
    instructions_i18n JSONB NOT NULL,
    default_sample_size INTEGER,
    equipment_i18n JSONB,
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
    CONSTRAINT ck_sampling_revision_number CHECK (revision_number > 0),
    CONSTRAINT ck_sampling_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_sampling_instructions CHECK (shared.is_valid_i18n_text(instructions_i18n)),
    CONSTRAINT ck_sampling_size CHECK (default_sample_size IS NULL OR default_sample_size > 0),
    CONSTRAINT ck_sampling_equipment CHECK (
        equipment_i18n IS NULL OR shared.is_valid_i18n_text(equipment_i18n)
    ),
    CONSTRAINT ck_sampling_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_sampling_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT uq_sampling_revision UNIQUE (sampling_method_id, revision_number),
    CONSTRAINT uq_sampling_release UNIQUE (catalog_release_id, sampling_method_id)
);

CREATE TABLE agronomy.monitoring_metrics (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(100) NOT NULL UNIQUE,
    value_type agronomy.metric_value_type NOT NULL,
    unit_code VARCHAR(50),
    decimal_places SMALLINT NOT NULL DEFAULT 2,
    minimum_value NUMERIC,
    maximum_value NUMERIC,
    names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_metric_code CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$'),
    CONSTRAINT ck_metric_decimals CHECK (decimal_places BETWEEN 0 AND 8),
    CONSTRAINT ck_metric_range CHECK (
        minimum_value IS NULL OR maximum_value IS NULL OR maximum_value >= minimum_value
    ),
    CONSTRAINT ck_metric_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_metric_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
);

CREATE TABLE agronomy.threshold_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    rule_key UUID NOT NULL DEFAULT gen_random_uuid(),
    revision_number INTEGER NOT NULL DEFAULT 1,
    supersedes_id UUID,    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    target_crop_relation_id UUID NOT NULL REFERENCES agronomy.target_crop_relations(id) ON UPDATE CASCADE ON DELETE CASCADE,
    monitoring_metric_id UUID NOT NULL REFERENCES agronomy.monitoring_metrics(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    sampling_method_id UUID REFERENCES agronomy.sampling_methods(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    crop_stage_id UUID REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    cultivar_id UUID REFERENCES catalog.cultivars(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    technology_stack_id UUID REFERENCES catalog.technology_stacks(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    jurisdiction_code VARCHAR(32) REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    operator agronomy.threshold_operator NOT NULL,
    threshold_value NUMERIC,
    threshold_value_upper NUMERIC,
    minimum_samples INTEGER,
    action_level_i18n JSONB NOT NULL,
    rationale_i18n JSONB,
    source_document_id UUID NOT NULL REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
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
    CONSTRAINT fk_threshold_supersedes
        FOREIGN KEY (supersedes_id) REFERENCES agronomy.threshold_rules(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_threshold_revision CHECK (revision_number > 0),
    CONSTRAINT ck_threshold_not_self CHECK (supersedes_id IS NULL OR supersedes_id <> id),
    CONSTRAINT uq_threshold_revision UNIQUE (rule_key, revision_number),
    CONSTRAINT uq_threshold_release UNIQUE (catalog_release_id, rule_key),
    CONSTRAINT ck_threshold_values CHECK (
        (operator = 'PRESENCE' AND threshold_value IS NULL AND threshold_value_upper IS NULL)
        OR (operator = 'BETWEEN' AND threshold_value IS NOT NULL
            AND threshold_value_upper IS NOT NULL AND threshold_value_upper >= threshold_value)
        OR (operator NOT IN ('PRESENCE','BETWEEN') AND threshold_value IS NOT NULL
            AND threshold_value_upper IS NULL)
    ),
    CONSTRAINT ck_threshold_samples CHECK (minimum_samples IS NULL OR minimum_samples > 0),
    CONSTRAINT ck_threshold_action CHECK (shared.is_valid_i18n_text(action_level_i18n)),
    CONSTRAINT ck_threshold_rationale CHECK (
        rationale_i18n IS NULL OR shared.is_valid_i18n_text(rationale_i18n)
    ),
    CONSTRAINT ck_threshold_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_threshold_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
);

CREATE INDEX ix_threshold_lookup
ON agronomy.threshold_rules(
    target_crop_relation_id, crop_stage_id, cultivar_id, technology_stack_id, status
);

CREATE TABLE agronomy.control_methods (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    method_type agronomy.control_method_type NOT NULL,
    code VARCHAR(100) NOT NULL UNIQUE,
    names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_control_method_code CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$'),
    CONSTRAINT ck_control_method_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_control_method_descriptions CHECK (
        descriptions_i18n IS NULL OR shared.is_valid_i18n_text(descriptions_i18n)
    )
);

CREATE TABLE agronomy.control_actions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    control_method_id UUID NOT NULL REFERENCES agronomy.control_methods(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    code VARCHAR(150) NOT NULL UNIQUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_control_action_code CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$')
);

CREATE TABLE agronomy.control_action_revisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    control_action_id UUID NOT NULL REFERENCES agronomy.control_actions(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    revision_number INTEGER NOT NULL,
    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
    names_i18n JSONB NOT NULL,
    descriptions_i18n JSONB NOT NULL,
    instructions_i18n JSONB,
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
    CONSTRAINT ck_control_action_revision CHECK (revision_number > 0),
    CONSTRAINT ck_control_action_names CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_control_action_descriptions CHECK (shared.is_valid_i18n_text(descriptions_i18n)),
    CONSTRAINT ck_control_action_instructions CHECK (
        instructions_i18n IS NULL OR shared.is_valid_i18n_text(instructions_i18n)
    ),
    CONSTRAINT ck_control_action_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_control_action_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT uq_control_action_revision UNIQUE (control_action_id, revision_number),
    CONSTRAINT uq_control_action_release UNIQUE (catalog_release_id, control_action_id)
);

CREATE TABLE agronomy.target_control_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    rule_key UUID NOT NULL DEFAULT gen_random_uuid(),
    revision_number INTEGER NOT NULL DEFAULT 1,
    supersedes_id UUID,    catalog_release_id UUID REFERENCES catalog.catalog_releases(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    target_crop_relation_id UUID NOT NULL REFERENCES agronomy.target_crop_relations(id) ON UPDATE CASCADE ON DELETE CASCADE,
    control_action_id UUID NOT NULL REFERENCES agronomy.control_actions(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    crop_stage_id UUID REFERENCES agronomy.crop_stages(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    jurisdiction_code VARCHAR(32) REFERENCES mipd.jurisdictions(code) ON UPDATE CASCADE ON DELETE RESTRICT,
    efficacy_level agronomy.efficacy_level NOT NULL DEFAULT 'UNKNOWN',
    rule_effect catalog.rule_effect NOT NULL DEFAULT 'UNKNOWN',
    conditions_i18n JSONB,
    rationale_i18n JSONB,
    source_document_id UUID NOT NULL REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE RESTRICT,
    status shared.publication_status NOT NULL DEFAULT 'DRAFT',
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
    CONSTRAINT fk_target_control_supersedes
        FOREIGN KEY (supersedes_id) REFERENCES agronomy.target_control_rules(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT ck_target_control_revision CHECK (revision_number > 0),
    CONSTRAINT ck_target_control_not_self CHECK (supersedes_id IS NULL OR supersedes_id <> id),
    CONSTRAINT uq_target_control_revision UNIQUE (rule_key, revision_number),
    CONSTRAINT uq_target_control_release UNIQUE (catalog_release_id, rule_key),
    CONSTRAINT ck_target_control_conditions CHECK (
        conditions_i18n IS NULL OR shared.is_valid_i18n_text(conditions_i18n)
    ),
    CONSTRAINT ck_target_control_rationale CHECK (
        rationale_i18n IS NULL OR shared.is_valid_i18n_text(rationale_i18n)
    ),
    CONSTRAINT ck_target_control_validity CHECK (
        valid_until IS NULL OR (valid_from IS NOT NULL AND valid_until > valid_from)
    ),
    CONSTRAINT ck_target_control_hash CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$')
);

CREATE TABLE agronomy.biological_control_agents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    agent_type agronomy.agent_type NOT NULL,
    scientific_name VARCHAR(255),
    strain_or_isolate VARCHAR(255),
    canonical_code VARCHAR(100),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_bio_agent_identity CHECK (
        scientific_name IS NOT NULL OR canonical_code IS NOT NULL
    ),
    CONSTRAINT ck_bio_agent_code CHECK (
        canonical_code IS NULL OR canonical_code ~ '^[A-Z0-9][A-Z0-9_.-]*$'
    )
);

CREATE TABLE agronomy.biological_agent_targets (
    biological_agent_id UUID NOT NULL REFERENCES agronomy.biological_control_agents(id) ON UPDATE CASCADE ON DELETE CASCADE,
    target_crop_relation_id UUID NOT NULL REFERENCES agronomy.target_crop_relations(id) ON UPDATE CASCADE ON DELETE CASCADE,
    efficacy_level agronomy.efficacy_level NOT NULL DEFAULT 'UNKNOWN',
    source_document_id UUID REFERENCES integration.source_documents(id) ON UPDATE CASCADE ON DELETE SET NULL,
    valid_from DATE NOT NULL DEFAULT DATE '0001-01-01',
    valid_until DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (biological_agent_id, target_crop_relation_id, valid_from),
    CONSTRAINT ck_bio_agent_target_dates CHECK (valid_until IS NULL OR valid_until >= valid_from)
);

CREATE TRIGGER trg_crop_stages_updated_at BEFORE UPDATE ON agronomy.crop_stages
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_crop_stage_revisions_updated_at BEFORE UPDATE ON agronomy.crop_stage_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_targets_updated_at BEFORE UPDATE ON agronomy.biological_targets
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_target_revisions_updated_at BEFORE UPDATE ON agronomy.biological_target_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_target_crop_updated_at BEFORE UPDATE ON agronomy.target_crop_relations
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_target_windows_updated_at BEFORE UPDATE ON agronomy.target_stage_windows
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_sampling_methods_updated_at BEFORE UPDATE ON agronomy.sampling_methods
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_sampling_revisions_updated_at BEFORE UPDATE ON agronomy.sampling_method_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_metrics_updated_at BEFORE UPDATE ON agronomy.monitoring_metrics
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_thresholds_updated_at BEFORE UPDATE ON agronomy.threshold_rules
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_thresholds_publication_metadata
BEFORE INSERT OR UPDATE ON agronomy.threshold_rules
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_thresholds_immutable
BEFORE UPDATE OR DELETE ON agronomy.threshold_rules
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();
CREATE TRIGGER trg_control_methods_updated_at BEFORE UPDATE ON agronomy.control_methods
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_control_actions_updated_at BEFORE UPDATE ON agronomy.control_actions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_control_action_revisions_updated_at BEFORE UPDATE ON agronomy.control_action_revisions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_target_control_rules_updated_at BEFORE UPDATE ON agronomy.target_control_rules
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();
CREATE TRIGGER trg_target_control_rules_publication_metadata
BEFORE INSERT OR UPDATE ON agronomy.target_control_rules
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_target_control_rules_immutable
BEFORE UPDATE OR DELETE ON agronomy.target_control_rules
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();
CREATE TRIGGER trg_bio_agents_updated_at BEFORE UPDATE ON agronomy.biological_control_agents
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_crop_stage_revision_metadata
BEFORE INSERT OR UPDATE ON agronomy.crop_stage_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_crop_stage_revision_immutable
BEFORE UPDATE OR DELETE ON agronomy.crop_stage_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_target_revision_metadata
BEFORE INSERT OR UPDATE ON agronomy.biological_target_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_target_revision_immutable
BEFORE UPDATE OR DELETE ON agronomy.biological_target_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_sampling_revision_metadata
BEFORE INSERT OR UPDATE ON agronomy.sampling_method_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_sampling_revision_immutable
BEFORE UPDATE OR DELETE ON agronomy.sampling_method_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

CREATE TRIGGER trg_control_action_revision_metadata
BEFORE INSERT OR UPDATE ON agronomy.control_action_revisions
FOR EACH ROW EXECUTE FUNCTION shared.assert_revision_publication_metadata();
CREATE TRIGGER trg_control_action_revision_immutable
BEFORE UPDATE OR DELETE ON agronomy.control_action_revisions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_published_revision_mutation();

GRANT SELECT ON agronomy.crop_stages,agronomy.biological_targets,
    agronomy.target_crop_relations,agronomy.target_stage_windows,
    agronomy.sampling_methods,agronomy.monitoring_metrics,
    agronomy.control_methods,agronomy.control_actions,
    agronomy.biological_control_agents,agronomy.biological_agent_targets
TO agrisentry_runtime;

GRANT SELECT ON ALL TABLES IN SCHEMA agronomy TO agrisentry_worker;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA agronomy
TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations(version, description)
VALUES (
    '022_v2_phytosanitary_catalog',
    'Universal targets, phenology, monitoring, thresholds, controls and biological agents'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
