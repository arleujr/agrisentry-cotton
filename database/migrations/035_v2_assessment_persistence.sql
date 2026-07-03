-- AgriSentry - Cotton
-- V2 Part 4A.2 / Migration 035
-- Durable and explainable application-assessment aggregate

BEGIN;

DO $types$
BEGIN
    IF to_regtype('decision.assessment_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE decision.assessment_status AS ENUM (
                'PENDING',
                'QUEUED',
                'RUNNING',
                'COMPLETED',
                'FAILED',
                'CANCELED',
                'EXPIRED'
            )
        $ddl$;
    END IF;

    IF to_regtype('decision.assessment_decision') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE decision.assessment_decision AS ENUM (
                'ELIGIBLE',
                'ELIGIBLE_WITH_CONDITIONS',
                'WARNING',
                'BLOCKED',
                'INSUFFICIENT_DATA'
            )
        $ddl$;
    END IF;

    IF to_regtype('decision.check_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE decision.check_status AS ENUM (
                'PASSED',
                'FAILED',
                'WARNING',
                'NOT_APPLICABLE',
                'UNKNOWN'
            )
        $ddl$;
    END IF;

    IF to_regtype('decision.check_severity') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE decision.check_severity AS ENUM (
                'HARD_BLOCK',
                'CONDITIONAL',
                'WARNING',
                'INFO'
            )
        $ddl$;
    END IF;

    IF to_regtype('decision.candidate_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE decision.candidate_type AS ENUM (
                'ACTIVE_INGREDIENT',
                'BIOLOGICAL_AGENT',
                'CONTROL_ACTION',
                'MIXTURE'
            )
        $ddl$;
    END IF;

    IF to_regtype('decision.evidence_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE decision.evidence_type AS ENUM (
                'SOURCE_DOCUMENT',
                'CATALOG_REVISION',
                'LABEL_VERSION',
                'REGISTERED_USE_PATTERN',
                'TRAIT_COMPATIBILITY',
                'STACK_APPLICATION_RULE',
                'THRESHOLD_RULE',
                'MIXTURE_RULE',
                'STEWARDSHIP_RULE',
                'SPATIAL_METRIC',
                'WEATHER_SNAPSHOT',
                'SCOUTING_OBSERVATION',
                'APPLICATION_HISTORY',
                'OTHER'
            )
        $ddl$;
    END IF;
END;
$types$;

CREATE TABLE decision.check_definitions (
    code                VARCHAR(100) PRIMARY KEY,
    display_order       SMALLINT NOT NULL,
    default_severity    decision.check_severity NOT NULL,
    names_i18n          JSONB NOT NULL,
    descriptions_i18n   JSONB,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_check_definitions_code
        CHECK (code ~ '^[A-Z][A-Z0-9_.-]*$'),
    CONSTRAINT ck_check_definitions_order
        CHECK (display_order > 0),
    CONSTRAINT ck_check_definitions_names
        CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_check_definitions_descriptions
        CHECK (
            descriptions_i18n IS NULL
            OR shared.is_valid_i18n_text(descriptions_i18n)
        ),
    CONSTRAINT uq_check_definitions_order
        UNIQUE (display_order)
);

INSERT INTO decision.check_definitions (
    code,
    display_order,
    default_severity,
    names_i18n
)
VALUES
    ('TENANT_AUTHORIZATION', 10, 'HARD_BLOCK', '{"pt-BR":"Autorização do tenant","en":"Tenant authorization"}'),
    ('INPUT_COMPLETENESS', 20, 'HARD_BLOCK', '{"pt-BR":"Completude dos dados","en":"Input completeness"}'),
    ('CROP_CYCLE_STATE', 30, 'HARD_BLOCK', '{"pt-BR":"Estado do ciclo","en":"Crop-cycle state"}'),
    ('CULTIVAR_VERIFICATION', 40, 'HARD_BLOCK', '{"pt-BR":"Validação da cultivar","en":"Cultivar verification"}'),
    ('TECHNOLOGY_STACK_VERIFICATION', 50, 'HARD_BLOCK', '{"pt-BR":"Validação da tecnologia","en":"Technology-stack verification"}'),
    ('TARGET_EFFECTIVENESS', 60, 'HARD_BLOCK', '{"pt-BR":"Eficácia sobre o alvo","en":"Target effectiveness"}'),
    ('ACTION_THRESHOLD', 70, 'CONDITIONAL', '{"pt-BR":"Nível de ação","en":"Action threshold"}'),
    ('PRODUCT_REGISTRATION', 80, 'HARD_BLOCK', '{"pt-BR":"Registro regulatório","en":"Product registration"}'),
    ('LABEL_USE_PATTERN', 90, 'HARD_BLOCK', '{"pt-BR":"Padrão de uso da bula","en":"Label use pattern"}'),
    ('PHENOLOGY_WINDOW', 100, 'HARD_BLOCK', '{"pt-BR":"Janela fenológica","en":"Phenology window"}'),
    ('TRAIT_COMPATIBILITY', 110, 'HARD_BLOCK', '{"pt-BR":"Compatibilidade genética","en":"Trait compatibility"}'),
    ('STACK_APPLICATION_MODE', 120, 'HARD_BLOCK', '{"pt-BR":"Modalidade permitida","en":"Allowed application mode"}'),
    ('STACK_CUTOFF', 130, 'HARD_BLOCK', '{"pt-BR":"Limite da tecnologia","en":"Technology cut-off"}'),
    ('MIXTURE_COMPATIBILITY', 140, 'HARD_BLOCK', '{"pt-BR":"Compatibilidade da mistura","en":"Mixture compatibility"}'),
    ('WEATHER_WINDOW', 150, 'HARD_BLOCK', '{"pt-BR":"Condição climática","en":"Weather window"}'),
    ('APPLICATION_HISTORY', 160, 'CONDITIONAL', '{"pt-BR":"Histórico de aplicações","en":"Application history"}'),
    ('CARRYOVER', 170, 'HARD_BLOCK', '{"pt-BR":"Efeito residual","en":"Carryover"}'),
    ('STEWARDSHIP_PROGRAM', 180, 'HARD_BLOCK', '{"pt-BR":"Programa de stewardship","en":"Stewardship program"}'),
    ('REFUGE_AREA', 190, 'HARD_BLOCK', '{"pt-BR":"Área de refúgio","en":"Refuge area"}'),
    ('REFUGE_DISTANCE', 200, 'HARD_BLOCK', '{"pt-BR":"Distância do refúgio","en":"Refuge distance"}'),
    ('REFUGE_CONFIGURATION', 210, 'HARD_BLOCK', '{"pt-BR":"Configuração do refúgio","en":"Refuge configuration"}'),
    ('BT_TARGET_PROFILE', 220, 'CONDITIONAL', '{"pt-BR":"Proteção Bt sobre o alvo","en":"Bt target profile"}'),
    ('RESISTANCE_MANAGEMENT', 230, 'WARNING', '{"pt-BR":"Manejo de resistência","en":"Resistance management"}'),
    ('INTEGRATED_ALTERNATIVES', 240, 'INFO', '{"pt-BR":"Alternativas integradas","en":"Integrated alternatives"}')
ON CONFLICT (code) DO NOTHING;

CREATE TABLE decision.application_assessments (
    organization_id          UUID NOT NULL,
    id                       UUID NOT NULL DEFAULT gen_random_uuid(),
    crop_cycle_id            UUID NOT NULL,
    biological_target_id     UUID NOT NULL,
    scouting_observation_id  UUID,
    requested_application_mode catalog.application_mode,
    planned_at               TIMESTAMPTZ,
    status                   decision.assessment_status
                             NOT NULL DEFAULT 'PENDING',
    final_decision           decision.assessment_decision,
    decision_summary_i18n    JSONB,
    request_payload          JSONB NOT NULL,
    normalized_input         JSONB,
    result_document          JSONB,
    job_id                   UUID,
    parent_assessment_id     UUID,
    request_hash_sha256      VARCHAR(64) NOT NULL,
    completed_at             TIMESTAMPTZ,
    failure_code             VARCHAR(100),
    failure_message          TEXT,
    created_by               UUID,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_application_assessments
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_application_assessments_cycle
        FOREIGN KEY (organization_id, crop_cycle_id)
        REFERENCES tenant.field_crop_cycles (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_application_assessments_target
        FOREIGN KEY (biological_target_id)
        REFERENCES agronomy.biological_targets (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_application_assessments_observation
        FOREIGN KEY (organization_id, scouting_observation_id)
        REFERENCES tenant.scouting_observations (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_application_assessments_job
        FOREIGN KEY (organization_id, job_id)
        REFERENCES decision.jobs (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_application_assessments_parent
        FOREIGN KEY (organization_id, parent_assessment_id)
        REFERENCES decision.application_assessments (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_application_assessments_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_application_assessments_summary
        CHECK (
            decision_summary_i18n IS NULL
            OR shared.is_valid_i18n_text(decision_summary_i18n)
        ),
    CONSTRAINT ck_application_assessments_request
        CHECK (jsonb_typeof(request_payload) = 'object'),
    CONSTRAINT ck_application_assessments_normalized
        CHECK (
            normalized_input IS NULL
            OR jsonb_typeof(normalized_input) = 'object'
        ),
    CONSTRAINT ck_application_assessments_result
        CHECK (
            result_document IS NULL
            OR jsonb_typeof(result_document) = 'object'
        ),
    CONSTRAINT ck_application_assessments_hash
        CHECK (request_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_application_assessments_completion
        CHECK (
            status <> 'COMPLETED'
            OR (
                final_decision IS NOT NULL
                AND completed_at IS NOT NULL
                AND result_document IS NOT NULL
            )
        )
);

CREATE INDEX ix_application_assessments_cycle
    ON decision.application_assessments (
        organization_id,
        crop_cycle_id,
        created_at DESC
    );

CREATE INDEX ix_application_assessments_status
    ON decision.application_assessments (
        status,
        created_at
    );

ALTER TABLE tenant.field_applications
    ADD CONSTRAINT fk_field_applications_assessment
    FOREIGN KEY (organization_id, assessment_id)
    REFERENCES decision.application_assessments (organization_id, id)
    ON UPDATE CASCADE
    ON DELETE SET NULL;

CREATE TABLE decision.assessment_candidates (
    organization_id       UUID NOT NULL,
    id                    UUID NOT NULL DEFAULT gen_random_uuid(),
    assessment_id         UUID NOT NULL,
    candidate_type        decision.candidate_type NOT NULL,
    active_ingredient_id  UUID,
    biological_agent_id   UUID,
    control_action_id     UUID,
    application_mode      catalog.application_mode,
    sequence_no           SMALLINT NOT NULL,
    decision              decision.assessment_decision,
    score                 NUMERIC(9,4),
    summary_i18n          JSONB,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_assessment_candidates
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_assessment_candidates_assessment
        FOREIGN KEY (organization_id, assessment_id)
        REFERENCES decision.application_assessments (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_assessment_candidates_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES catalog.active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_assessment_candidates_agent
        FOREIGN KEY (biological_agent_id)
        REFERENCES agronomy.biological_control_agents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_assessment_candidates_action
        FOREIGN KEY (control_action_id)
        REFERENCES agronomy.control_actions (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_assessment_candidates_sequence
        CHECK (sequence_no > 0),
    CONSTRAINT ck_assessment_candidates_reference
        CHECK (
            (
                candidate_type = 'ACTIVE_INGREDIENT'
                AND active_ingredient_id IS NOT NULL
                AND biological_agent_id IS NULL
                AND control_action_id IS NULL
            )
            OR (
                candidate_type = 'BIOLOGICAL_AGENT'
                AND biological_agent_id IS NOT NULL
                AND active_ingredient_id IS NULL
                AND control_action_id IS NULL
            )
            OR (
                candidate_type = 'CONTROL_ACTION'
                AND control_action_id IS NOT NULL
                AND active_ingredient_id IS NULL
                AND biological_agent_id IS NULL
            )
            OR (
                candidate_type = 'MIXTURE'
                AND active_ingredient_id IS NULL
                AND biological_agent_id IS NULL
                AND control_action_id IS NULL
            )
        ),
    CONSTRAINT ck_assessment_candidates_summary
        CHECK (
            summary_i18n IS NULL
            OR shared.is_valid_i18n_text(summary_i18n)
        ),
    CONSTRAINT uq_assessment_candidates_sequence
        UNIQUE (
            organization_id,
            assessment_id,
            sequence_no
        ),
    CONSTRAINT uq_assessment_candidates_identity
        UNIQUE (
            organization_id,
            assessment_id,
            id
        )
);

CREATE TABLE decision.assessment_candidate_components (
    organization_id          UUID NOT NULL,
    candidate_id             UUID NOT NULL,
    sequence_no              SMALLINT NOT NULL,
    component_type           catalog.mixture_component_type NOT NULL,
    active_ingredient_id     UUID,
    biological_agent_id      UUID,
    external_component_code  VARCHAR(150),
    created_at               TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_assessment_candidate_components
        PRIMARY KEY (
            organization_id,
            candidate_id,
            sequence_no
        ),
    CONSTRAINT fk_assessment_candidate_components_candidate
        FOREIGN KEY (organization_id, candidate_id)
        REFERENCES decision.assessment_candidates (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_assessment_candidate_components_ingredient
        FOREIGN KEY (active_ingredient_id)
        REFERENCES catalog.active_ingredients (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_assessment_candidate_components_agent
        FOREIGN KEY (biological_agent_id)
        REFERENCES agronomy.biological_control_agents (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_assessment_candidate_components_sequence
        CHECK (sequence_no > 0),
    CONSTRAINT ck_assessment_candidate_components_reference
        CHECK (
            num_nonnulls(
                active_ingredient_id,
                biological_agent_id,
                external_component_code
            ) = 1
        )
);

CREATE TABLE decision.assessment_check_results (
    organization_id   UUID NOT NULL,
    id                UUID NOT NULL DEFAULT gen_random_uuid(),
    assessment_id     UUID NOT NULL,
    candidate_id      UUID,
    check_code        VARCHAR(100) NOT NULL,
    sequence_no       SMALLINT NOT NULL,
    status            decision.check_status NOT NULL,
    severity          decision.check_severity NOT NULL,
    rule_effect       catalog.rule_effect,
    is_blocking       BOOLEAN NOT NULL DEFAULT FALSE,
    message_i18n      JSONB NOT NULL,
    details           JSONB NOT NULL DEFAULT '{}'::JSONB,
    started_at        TIMESTAMPTZ,
    completed_at      TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_assessment_check_results
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_assessment_checks_assessment
        FOREIGN KEY (organization_id, assessment_id)
        REFERENCES decision.application_assessments (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_assessment_checks_candidate
        FOREIGN KEY (
            organization_id,
            assessment_id,
            candidate_id
        )
        REFERENCES decision.assessment_candidates (
            organization_id,
            assessment_id,
            id
        )
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_assessment_checks_definition
        FOREIGN KEY (check_code)
        REFERENCES decision.check_definitions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_assessment_checks_sequence
        CHECK (sequence_no > 0),
    CONSTRAINT ck_assessment_checks_message
        CHECK (shared.is_valid_i18n_text(message_i18n)),
    CONSTRAINT ck_assessment_checks_details
        CHECK (jsonb_typeof(details) = 'object'),
    CONSTRAINT ck_assessment_checks_time
        CHECK (
            completed_at IS NULL
            OR started_at IS NULL
            OR completed_at >= started_at
        ),
    CONSTRAINT uq_assessment_checks_sequence
        UNIQUE (
            organization_id,
            assessment_id,
            candidate_id,
            sequence_no
        ),
    CONSTRAINT uq_assessment_checks_identity
        UNIQUE (
            organization_id,
            assessment_id,
            id
        )
);

CREATE INDEX ix_assessment_checks_assessment
    ON decision.assessment_check_results (
        organization_id,
        assessment_id,
        sequence_no
    );

CREATE UNIQUE INDEX uq_assessment_checks_effective_sequence
    ON decision.assessment_check_results (
        organization_id,
        assessment_id,
        COALESCE(
            candidate_id,
            '00000000-0000-0000-0000-000000000000'::UUID
        ),
        sequence_no
    );

CREATE TABLE decision.assessment_evidence (
    organization_id      UUID NOT NULL,
    id                   UUID NOT NULL DEFAULT gen_random_uuid(),
    assessment_id        UUID NOT NULL,
    check_result_id      UUID,
    candidate_id         UUID,
    evidence_type        decision.evidence_type NOT NULL,
    source_schema        NAME,
    source_table         NAME,
    source_id            UUID,
    source_revision      INTEGER,
    content_hash_sha256  VARCHAR(64),
    excerpt              JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_assessment_evidence
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_assessment_evidence_assessment
        FOREIGN KEY (organization_id, assessment_id)
        REFERENCES decision.application_assessments (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_assessment_evidence_check
        FOREIGN KEY (
            organization_id,
            assessment_id,
            check_result_id
        )
        REFERENCES decision.assessment_check_results (
            organization_id,
            assessment_id,
            id
        )
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_assessment_evidence_candidate
        FOREIGN KEY (
            organization_id,
            assessment_id,
            candidate_id
        )
        REFERENCES decision.assessment_candidates (
            organization_id,
            assessment_id,
            id
        )
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_assessment_evidence_source
        CHECK (
            source_id IS NULL
            OR (
                source_schema IS NOT NULL
                AND source_table IS NOT NULL
            )
        ),
    CONSTRAINT ck_assessment_evidence_hash
        CHECK (
            content_hash_sha256 IS NULL
            OR content_hash_sha256 ~ '^[0-9a-f]{64}$'
        ),
    CONSTRAINT ck_assessment_evidence_excerpt
        CHECK (jsonb_typeof(excerpt) = 'object')
);

CREATE TABLE decision.assessment_input_snapshots (
    organization_id       UUID NOT NULL,
    assessment_id         UUID NOT NULL,
    snapshot_version      SMALLINT NOT NULL DEFAULT 1,
    crop_cycle_snapshot   JSONB NOT NULL,
    scouting_snapshot     JSONB,
    weather_snapshot      JSONB,
    history_snapshot      JSONB,
    stewardship_snapshot  JSONB,
    spatial_snapshot      JSONB,
    catalog_version       VARCHAR(100),
    snapshot_hash_sha256  VARCHAR(64) NOT NULL,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_assessment_input_snapshots
        PRIMARY KEY (
            organization_id,
            assessment_id,
            snapshot_version
        ),
    CONSTRAINT fk_assessment_input_snapshots_assessment
        FOREIGN KEY (organization_id, assessment_id)
        REFERENCES decision.application_assessments (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_assessment_input_snapshots_json
        CHECK (
            jsonb_typeof(crop_cycle_snapshot) = 'object'
            AND (
                scouting_snapshot IS NULL
                OR jsonb_typeof(scouting_snapshot) = 'object'
            )
            AND (
                weather_snapshot IS NULL
                OR jsonb_typeof(weather_snapshot) = 'object'
            )
            AND (
                history_snapshot IS NULL
                OR jsonb_typeof(history_snapshot) = 'object'
            )
            AND (
                stewardship_snapshot IS NULL
                OR jsonb_typeof(stewardship_snapshot) = 'object'
            )
            AND (
                spatial_snapshot IS NULL
                OR jsonb_typeof(spatial_snapshot) = 'object'
            )
        ),
    CONSTRAINT ck_assessment_input_snapshots_hash
        CHECK (snapshot_hash_sha256 ~ '^[0-9a-f]{64}$')
);

CREATE TABLE decision.assessment_rule_snapshots (
    organization_id       UUID NOT NULL,
    assessment_id         UUID NOT NULL,
    sequence_no           INTEGER NOT NULL,
    rule_schema           NAME NOT NULL,
    rule_table            NAME NOT NULL,
    rule_id               UUID NOT NULL,
    revision_number       INTEGER,
    content_hash_sha256   VARCHAR(64),
    snapshot              JSONB NOT NULL,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_assessment_rule_snapshots
        PRIMARY KEY (
            organization_id,
            assessment_id,
            sequence_no
        ),
    CONSTRAINT fk_assessment_rule_snapshots_assessment
        FOREIGN KEY (organization_id, assessment_id)
        REFERENCES decision.application_assessments (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_assessment_rule_snapshots_sequence
        CHECK (sequence_no > 0),
    CONSTRAINT ck_assessment_rule_snapshots_hash
        CHECK (
            content_hash_sha256 IS NULL
            OR content_hash_sha256 ~ '^[0-9a-f]{64}$'
        ),
    CONSTRAINT ck_assessment_rule_snapshots_snapshot
        CHECK (jsonb_typeof(snapshot) = 'object'),
    CONSTRAINT uq_assessment_rule_snapshot_identity
        UNIQUE (
            organization_id,
            assessment_id,
            rule_schema,
            rule_table,
            rule_id
        )
);

CREATE OR REPLACE FUNCTION decision.assert_assessment_context()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, tenant, decision
AS $$
DECLARE
    observation_cycle_id UUID;
    observation_target_id UUID;
    parent_cycle_id UUID;
    parent_target_id UUID;
BEGIN
    IF NEW.scouting_observation_id IS NOT NULL THEN
        SELECT
            session.crop_cycle_id,
            observation.biological_target_id
        INTO
            observation_cycle_id,
            observation_target_id
        FROM tenant.scouting_observations AS observation
        JOIN tenant.scouting_sessions AS session
          ON session.organization_id = observation.organization_id
         AND session.id = observation.scouting_session_id
        WHERE observation.organization_id = NEW.organization_id
          AND observation.id = NEW.scouting_observation_id;

        IF observation_cycle_id IS NULL
           OR observation_cycle_id <> NEW.crop_cycle_id
           OR observation_target_id <> NEW.biological_target_id
        THEN
            RAISE EXCEPTION
                'Scouting observation must match assessment crop cycle and target'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    IF NEW.parent_assessment_id IS NOT NULL THEN
        SELECT
            parent.crop_cycle_id,
            parent.biological_target_id
        INTO
            parent_cycle_id,
            parent_target_id
        FROM decision.application_assessments AS parent
        WHERE parent.organization_id = NEW.organization_id
          AND parent.id = NEW.parent_assessment_id;

        IF parent_cycle_id IS NULL
           OR parent_cycle_id <> NEW.crop_cycle_id
           OR parent_target_id <> NEW.biological_target_id
        THEN
            RAISE EXCEPTION
                'Reassessment must preserve crop cycle and biological target'
                USING ERRCODE = '23514';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

ALTER FUNCTION decision.assert_assessment_context()
    OWNER TO agrisentry_admin;

CREATE OR REPLACE FUNCTION tenant.assert_application_assessment_context()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, tenant, decision
AS $$
DECLARE
    assessment_cycle_id UUID;
BEGIN
    IF NEW.assessment_id IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT assessment.crop_cycle_id
    INTO assessment_cycle_id
    FROM decision.application_assessments AS assessment
    WHERE assessment.organization_id = NEW.organization_id
      AND assessment.id = NEW.assessment_id;

    IF assessment_cycle_id IS NULL
       OR assessment_cycle_id <> NEW.crop_cycle_id
    THEN
        RAISE EXCEPTION
            'Application history and assessment must belong to the same crop cycle'
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

ALTER FUNCTION tenant.assert_application_assessment_context()
    OWNER TO agrisentry_admin;

CREATE OR REPLACE FUNCTION decision.prevent_completed_assessment_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' AND OLD.status = 'COMPLETED' THEN
        RAISE EXCEPTION
            'Completed assessment % cannot be deleted',
            OLD.id
            USING ERRCODE = '55000';
    END IF;

    IF TG_OP = 'UPDATE' AND OLD.status = 'COMPLETED' THEN
        RAISE EXCEPTION
            'Completed assessment % is immutable; create a reassessment',
            OLD.id
            USING ERRCODE = '55000';
    END IF;

    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_application_assessments_context
BEFORE INSERT OR UPDATE OF
    organization_id,
    crop_cycle_id,
    biological_target_id,
    scouting_observation_id,
    parent_assessment_id
ON decision.application_assessments
FOR EACH ROW
EXECUTE FUNCTION decision.assert_assessment_context();

CREATE TRIGGER trg_field_applications_assessment_context
BEFORE INSERT OR UPDATE OF
    organization_id,
    crop_cycle_id,
    assessment_id
ON tenant.field_applications
FOR EACH ROW
EXECUTE FUNCTION tenant.assert_application_assessment_context();

CREATE TRIGGER trg_check_definitions_updated_at
BEFORE UPDATE ON decision.check_definitions
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_application_assessments_updated_at
BEFORE UPDATE ON decision.application_assessments
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_application_assessments_immutable
BEFORE UPDATE OR DELETE ON decision.application_assessments
FOR EACH ROW EXECUTE FUNCTION decision.prevent_completed_assessment_mutation();

CREATE TRIGGER trg_assessment_input_snapshots_append_only
BEFORE UPDATE OR DELETE ON decision.assessment_input_snapshots
FOR EACH ROW EXECUTE FUNCTION shared.prevent_mutation();

CREATE TRIGGER trg_assessment_rule_snapshots_append_only
BEFORE UPDATE OR DELETE ON decision.assessment_rule_snapshots
FOR EACH ROW EXECUTE FUNCTION shared.prevent_mutation();

CREATE TRIGGER trg_assessment_evidence_append_only
BEFORE UPDATE OR DELETE ON decision.assessment_evidence
FOR EACH ROW EXECUTE FUNCTION shared.prevent_mutation();

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '035_v2_assessment_persistence',
    'Assessment definitions, candidates, checks, evidence and immutable snapshots'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
