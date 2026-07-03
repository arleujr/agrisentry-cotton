-- AgriSentry - Cotton
-- V2 Part 4A.2 / Migration 036
-- Fail-closed precedence, per-candidate aggregation, assessment completion
-- and transactional enqueue through the outbox

BEGIN;

CREATE OR REPLACE FUNCTION decision.rule_effect_rank(
    effect catalog.rule_effect
)
RETURNS SMALLINT
LANGUAGE sql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT CASE effect
        WHEN 'ALLOW' THEN 10
        WHEN 'ALLOW_WITH_CONDITIONS' THEN 20
        WHEN 'RESTRICT' THEN 30
        WHEN 'PROHIBIT' THEN 40
        WHEN 'UNKNOWN' THEN 50
    END::SMALLINT
$$;

CREATE OR REPLACE FUNCTION decision.most_restrictive_effect(
    effects catalog.rule_effect[]
)
RETURNS catalog.rule_effect
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
AS $$
    SELECT effect
    FROM unnest(effects) AS effect
    ORDER BY decision.rule_effect_rank(effect) DESC
    LIMIT 1
$$;

CREATE OR REPLACE FUNCTION decision.mixture_effect_rank(
    effect catalog.mixture_effect
)
RETURNS SMALLINT
LANGUAGE sql
IMMUTABLE
STRICT
PARALLEL SAFE
AS $$
    SELECT CASE effect
        WHEN 'COMPATIBLE' THEN 10
        WHEN 'CONDITIONAL' THEN 20
        WHEN 'NOT_RECOMMENDED' THEN 30
        WHEN 'PROHIBITED' THEN 40
        WHEN 'UNKNOWN' THEN 50
    END::SMALLINT
$$;

CREATE OR REPLACE FUNCTION decision.derive_candidate_decision(
    p_organization_id UUID,
    p_assessment_id UUID,
    p_candidate_id UUID
)
RETURNS decision.assessment_decision
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    has_hard_block BOOLEAN;
    has_unknown BOOLEAN;
    has_conditional BOOLEAN;
    has_warning BOOLEAN;
    check_count INTEGER;
BEGIN
    SELECT
        count(*),
        COALESCE(bool_or(
            status = 'FAILED'
            AND severity = 'HARD_BLOCK'
            AND is_blocking
        ), FALSE),
        COALESCE(bool_or(status = 'UNKNOWN'), FALSE),
        COALESCE(bool_or(
            severity = 'CONDITIONAL'
            AND status IN ('WARNING', 'FAILED')
        ), FALSE),
        COALESCE(bool_or(
            severity = 'WARNING'
            AND status IN ('WARNING', 'FAILED')
        ), FALSE)
    INTO
        check_count,
        has_hard_block,
        has_unknown,
        has_conditional,
        has_warning
    FROM decision.assessment_check_results
    WHERE organization_id = p_organization_id
      AND assessment_id = p_assessment_id
      AND (
          candidate_id IS NULL
          OR candidate_id = p_candidate_id
      );

    IF check_count = 0 THEN
        RETURN 'INSUFFICIENT_DATA';
    ELSIF has_hard_block THEN
        RETURN 'BLOCKED';
    ELSIF has_unknown THEN
        RETURN 'INSUFFICIENT_DATA';
    ELSIF has_conditional THEN
        RETURN 'ELIGIBLE_WITH_CONDITIONS';
    ELSIF has_warning THEN
        RETURN 'WARNING';
    ELSE
        RETURN 'ELIGIBLE';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION decision.derive_assessment_decision(
    p_organization_id UUID,
    p_assessment_id UUID
)
RETURNS decision.assessment_decision
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    global_hard_block BOOLEAN;
    global_unknown BOOLEAN;
    candidate_count INTEGER;
    has_eligible BOOLEAN;
    has_conditional BOOLEAN;
    has_warning BOOLEAN;
    has_insufficient BOOLEAN;
BEGIN
    SELECT
        COALESCE(bool_or(
            status = 'FAILED'
            AND severity = 'HARD_BLOCK'
            AND is_blocking
        ), FALSE),
        COALESCE(bool_or(status = 'UNKNOWN'), FALSE)
    INTO global_hard_block, global_unknown
    FROM decision.assessment_check_results
    WHERE organization_id = p_organization_id
      AND assessment_id = p_assessment_id
      AND candidate_id IS NULL;

    IF global_hard_block THEN
        RETURN 'BLOCKED';
    END IF;

    IF global_unknown THEN
        RETURN 'INSUFFICIENT_DATA';
    END IF;

    SELECT
        count(*),
        COALESCE(bool_or(decision = 'ELIGIBLE'), FALSE),
        COALESCE(bool_or(decision = 'ELIGIBLE_WITH_CONDITIONS'), FALSE),
        COALESCE(bool_or(decision = 'WARNING'), FALSE),
        COALESCE(bool_or(decision = 'INSUFFICIENT_DATA'), FALSE)
    INTO
        candidate_count,
        has_eligible,
        has_conditional,
        has_warning,
        has_insufficient
    FROM decision.assessment_candidates
    WHERE organization_id = p_organization_id
      AND assessment_id = p_assessment_id;

    IF candidate_count = 0 THEN
        RETURN 'INSUFFICIENT_DATA';
    ELSIF has_eligible THEN
        RETURN 'ELIGIBLE';
    ELSIF has_conditional THEN
        RETURN 'ELIGIBLE_WITH_CONDITIONS';
    ELSIF has_warning THEN
        RETURN 'WARNING';
    ELSIF has_insufficient THEN
        RETURN 'INSUFFICIENT_DATA';
    ELSE
        RETURN 'BLOCKED';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION decision.refresh_candidate_decisions(
    p_organization_id UUID,
    p_assessment_id UUID
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    updated_count INTEGER;
BEGIN
    UPDATE decision.assessment_candidates AS candidate
    SET decision = decision.derive_candidate_decision(
        p_organization_id,
        p_assessment_id,
        candidate.id
    )
    WHERE candidate.organization_id = p_organization_id
      AND candidate.assessment_id = p_assessment_id;

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    RETURN updated_count;
END;
$$;

CREATE OR REPLACE FUNCTION decision.enqueue_application_assessment(
    p_organization_id UUID,
    p_assessment_id UUID,
    p_created_by UUID,
    p_correlation_id TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, shared, decision, integration
AS $$
DECLARE
    created_job_id UUID := gen_random_uuid();
    assessment_payload JSONB;
    assessment_hash VARCHAR(64);
BEGIN
    IF NOT shared.tenant_matches(p_organization_id) THEN
        RAISE EXCEPTION 'Tenant context mismatch'
            USING ERRCODE = '42501';
    END IF;

    SELECT
        jsonb_build_object(
            'assessment_id', assessment.id,
            'organization_id', assessment.organization_id,
            'crop_cycle_id', assessment.crop_cycle_id,
            'biological_target_id', assessment.biological_target_id
        ),
        assessment.request_hash_sha256
    INTO assessment_payload, assessment_hash
    FROM decision.application_assessments AS assessment
    WHERE assessment.organization_id = p_organization_id
      AND assessment.id = p_assessment_id
      AND assessment.status = 'PENDING'
    FOR UPDATE;

    IF assessment_payload IS NULL THEN
        RAISE EXCEPTION
            'Pending assessment % was not found',
            p_assessment_id
            USING ERRCODE = 'P0002';
    END IF;

    INSERT INTO decision.jobs (
        organization_id,
        id,
        job_type,
        payload,
        payload_hash_sha256,
        correlation_id,
        created_by
    )
    VALUES (
        p_organization_id,
        created_job_id,
        'assessment.evaluate',
        assessment_payload,
        assessment_hash,
        p_correlation_id,
        p_created_by
    );

    INSERT INTO integration.outbox_events (
        organization_id,
        aggregate_type,
        aggregate_id,
        event_type,
        payload,
        deduplication_key,
        correlation_id
    )
    VALUES (
        p_organization_id,
        'application_assessment',
        p_assessment_id,
        'assessment.requested',
        jsonb_build_object(
            'assessment_id', p_assessment_id,
            'job_id', created_job_id,
            'organization_id', p_organization_id
        ),
        'assessment.requested:'
            || p_organization_id::TEXT
            || ':'
            || p_assessment_id::TEXT,
        p_correlation_id
    );

    UPDATE decision.application_assessments
    SET
        job_id = created_job_id,
        status = 'QUEUED'
    WHERE organization_id = p_organization_id
      AND id = p_assessment_id;

    RETURN created_job_id;
END;
$$;

ALTER FUNCTION decision.enqueue_application_assessment(
    UUID,
    UUID,
    UUID,
    TEXT
)
    OWNER TO agrisentry_admin;

CREATE OR REPLACE FUNCTION decision.complete_application_assessment(
    p_organization_id UUID,
    p_assessment_id UUID,
    p_summary_i18n JSONB,
    p_result_document JSONB
)
RETURNS decision.assessment_decision
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, shared, decision
AS $$
DECLARE
    final_result decision.assessment_decision;
BEGIN
    IF NOT shared.tenant_matches(p_organization_id) THEN
        RAISE EXCEPTION 'Tenant context mismatch'
            USING ERRCODE = '42501';
    END IF;

    IF p_summary_i18n IS NOT NULL
       AND NOT shared.is_valid_i18n_text(p_summary_i18n)
    THEN
        RAISE EXCEPTION 'Invalid multilingual assessment summary'
            USING ERRCODE = '23514';
    END IF;

    IF p_result_document IS NULL
       OR jsonb_typeof(p_result_document) <> 'object'
    THEN
        RAISE EXCEPTION 'Result document must be a JSON object'
            USING ERRCODE = '23514';
    END IF;

    PERFORM decision.refresh_candidate_decisions(
        p_organization_id,
        p_assessment_id
    );

    final_result := decision.derive_assessment_decision(
        p_organization_id,
        p_assessment_id
    );

    UPDATE decision.application_assessments
    SET
        status = 'COMPLETED',
        final_decision = final_result,
        decision_summary_i18n = p_summary_i18n,
        result_document = p_result_document,
        completed_at = CURRENT_TIMESTAMP
    WHERE organization_id = p_organization_id
      AND id = p_assessment_id
      AND status IN ('QUEUED', 'RUNNING');

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Assessment % cannot be completed from its current state',
            p_assessment_id
            USING ERRCODE = '55000';
    END IF;

    RETURN final_result;
END;
$$;

ALTER FUNCTION decision.complete_application_assessment(
    UUID,
    UUID,
    JSONB,
    JSONB
)
    OWNER TO agrisentry_admin;

CREATE OR REPLACE FUNCTION decision.prevent_completed_assessment_child_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    target_assessment_id UUID;
    target_organization_id UUID;
    assessment_state decision.assessment_status;
BEGIN
    IF TG_OP = 'DELETE' THEN
        target_assessment_id := OLD.assessment_id;
        target_organization_id := OLD.organization_id;
    ELSE
        target_assessment_id := NEW.assessment_id;
        target_organization_id := NEW.organization_id;
    END IF;

    SELECT status
    INTO assessment_state
    FROM decision.application_assessments
    WHERE organization_id = target_organization_id
      AND id = target_assessment_id;

    IF assessment_state = 'COMPLETED' THEN
        RAISE EXCEPTION
            'Child records of completed assessment % are immutable',
            target_assessment_id
            USING ERRCODE = '55000';
    END IF;

    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE OR REPLACE FUNCTION decision.prevent_completed_candidate_component_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    target_candidate_id UUID;
    target_organization_id UUID;
    target_assessment_id UUID;
    assessment_state decision.assessment_status;
BEGIN
    IF TG_OP = 'DELETE' THEN
        target_candidate_id := OLD.candidate_id;
        target_organization_id := OLD.organization_id;
    ELSE
        target_candidate_id := NEW.candidate_id;
        target_organization_id := NEW.organization_id;
    END IF;

    SELECT candidate.assessment_id
    INTO target_assessment_id
    FROM decision.assessment_candidates AS candidate
    WHERE candidate.organization_id = target_organization_id
      AND candidate.id = target_candidate_id;

    SELECT status
    INTO assessment_state
    FROM decision.application_assessments
    WHERE organization_id = target_organization_id
      AND id = target_assessment_id;

    IF assessment_state = 'COMPLETED' THEN
        RAISE EXCEPTION
            'Components of completed assessment % are immutable',
            target_assessment_id
            USING ERRCODE = '55000';
    END IF;

    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

CREATE TRIGGER trg_assessment_candidates_completed_guard
BEFORE UPDATE OR DELETE
ON decision.assessment_candidates
FOR EACH ROW
EXECUTE FUNCTION decision.prevent_completed_assessment_child_mutation();

CREATE TRIGGER trg_assessment_checks_completed_guard
BEFORE UPDATE OR DELETE
ON decision.assessment_check_results
FOR EACH ROW
EXECUTE FUNCTION decision.prevent_completed_assessment_child_mutation();

CREATE TRIGGER trg_assessment_components_completed_guard
BEFORE UPDATE OR DELETE
ON decision.assessment_candidate_components
FOR EACH ROW
EXECUTE FUNCTION decision.prevent_completed_candidate_component_mutation();

GRANT EXECUTE
    ON FUNCTION decision.rule_effect_rank(catalog.rule_effect),
       decision.most_restrictive_effect(catalog.rule_effect[]),
       decision.mixture_effect_rank(catalog.mixture_effect),
       decision.derive_candidate_decision(UUID, UUID, UUID),
       decision.derive_assessment_decision(UUID, UUID),
       decision.refresh_candidate_decisions(UUID, UUID)
    TO agrisentry_worker, agrisentry_admin;

GRANT EXECUTE
    ON FUNCTION decision.enqueue_application_assessment(
        UUID,
        UUID,
        UUID,
        TEXT
    )
    TO agrisentry_runtime, agrisentry_admin;

GRANT EXECUTE
    ON FUNCTION decision.complete_application_assessment(
        UUID,
        UUID,
        JSONB,
        JSONB
    )
    TO agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '036_v2_decision_precedence_enqueue',
    'Fail-closed precedence, candidate aggregation, completion and transactional enqueue'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
