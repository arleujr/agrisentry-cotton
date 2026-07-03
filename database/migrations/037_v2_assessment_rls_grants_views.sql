-- AgriSentry - Cotton
-- V2 Part 4A.2 / Migration 037
-- Multi-tenant security, least privilege and operational assessment views

BEGIN;

ALTER TABLE tenant.field_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.field_applications FORCE ROW LEVEL SECURITY;

ALTER TABLE tenant.application_components ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant.application_components FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.application_assessments ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.application_assessments FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.assessment_candidates ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.assessment_candidates FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.assessment_candidate_components ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.assessment_candidate_components FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.assessment_check_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.assessment_check_results FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.assessment_evidence ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.assessment_evidence FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.assessment_input_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.assessment_input_snapshots FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.assessment_rule_snapshots ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.assessment_rule_snapshots FORCE ROW LEVEL SECURITY;

CREATE POLICY field_applications_runtime
ON tenant.field_applications
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY application_components_runtime
ON tenant.application_components
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY assessments_runtime
ON decision.application_assessments
FOR ALL TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY assessment_candidates_runtime
ON decision.assessment_candidates
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY assessment_components_runtime
ON decision.assessment_candidate_components
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY assessment_checks_runtime
ON decision.assessment_check_results
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY assessment_evidence_runtime
ON decision.assessment_evidence
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY assessment_input_snapshots_runtime
ON decision.assessment_input_snapshots
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY assessment_rule_snapshots_runtime
ON decision.assessment_rule_snapshots
FOR SELECT TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

DO $policies$
DECLARE
    target REGCLASS;
    table_name TEXT;
BEGIN
    FOREACH table_name IN ARRAY ARRAY[
        'tenant.field_applications',
        'tenant.application_components',
        'decision.application_assessments',
        'decision.assessment_candidates',
        'decision.assessment_candidate_components',
        'decision.assessment_check_results',
        'decision.assessment_evidence',
        'decision.assessment_input_snapshots',
        'decision.assessment_rule_snapshots'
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

GRANT SELECT, INSERT, UPDATE, DELETE
    ON tenant.field_applications,
       tenant.application_components
    TO agrisentry_runtime;

GRANT SELECT, INSERT
    ON decision.application_assessments
    TO agrisentry_runtime;

GRANT SELECT
    ON decision.check_definitions,
       decision.assessment_candidates,
       decision.assessment_candidate_components,
       decision.assessment_check_results,
       decision.assessment_evidence,
       decision.assessment_input_snapshots,
       decision.assessment_rule_snapshots
    TO agrisentry_runtime;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON tenant.field_applications,
       tenant.application_components,
       decision.application_assessments,
       decision.assessment_candidates,
       decision.assessment_candidate_components,
       decision.assessment_check_results,
       decision.assessment_evidence,
       decision.assessment_input_snapshots,
       decision.assessment_rule_snapshots
    TO agrisentry_worker, agrisentry_admin;

GRANT SELECT
    ON decision.check_definitions
    TO agrisentry_worker, agrisentry_admin;

CREATE VIEW tenant.application_history_view
WITH (security_barrier = TRUE)
AS
SELECT
    application.organization_id,
    application.id,
    application.crop_cycle_id,
    application.assessment_id,
    application.status,
    application.application_mode,
    application.planned_at,
    application.applied_at,
    application.treated_area_ha,
    COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'sequence_no', component.sequence_no,
                'component_type', component.component_type,
                'active_ingredient_id', component.active_ingredient_id,
                'biological_agent_id', component.biological_agent_id,
                'registered_use_pattern_id', component.registered_use_pattern_id,
                'external_component_code', component.external_component_code,
                'rate_metadata', component.rate_metadata
            )
            ORDER BY component.sequence_no
        ) FILTER (WHERE component.id IS NOT NULL),
        '[]'::JSONB
    ) AS components
FROM tenant.field_applications AS application
LEFT JOIN tenant.application_components AS component
  ON component.organization_id = application.organization_id
 AND component.field_application_id = application.id
WHERE shared.tenant_matches(application.organization_id)
GROUP BY
    application.organization_id,
    application.id,
    application.crop_cycle_id,
    application.assessment_id,
    application.status,
    application.application_mode,
    application.planned_at,
    application.applied_at,
    application.treated_area_ha;

CREATE VIEW decision.assessment_status_view
WITH (security_barrier = TRUE)
AS
SELECT
    assessment.organization_id,
    assessment.id,
    assessment.crop_cycle_id,
    assessment.biological_target_id,
    assessment.status,
    assessment.final_decision,
    assessment.decision_summary_i18n,
    assessment.failure_code,
    assessment.failure_message,
    assessment.job_id,
    job.status AS job_status,
    assessment.created_at,
    assessment.completed_at
FROM decision.application_assessments AS assessment
LEFT JOIN decision.jobs AS job
  ON job.organization_id = assessment.organization_id
 AND job.id = assessment.job_id
WHERE shared.tenant_matches(assessment.organization_id);

CREATE VIEW decision.assessment_candidate_view
WITH (security_barrier = TRUE)
AS
SELECT
    candidate.organization_id,
    candidate.assessment_id,
    candidate.id AS candidate_id,
    candidate.sequence_no,
    candidate.candidate_type,
    candidate.active_ingredient_id,
    candidate.biological_agent_id,
    candidate.control_action_id,
    candidate.application_mode,
    candidate.decision,
    candidate.score,
    candidate.summary_i18n,
    COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'check_code', result.check_code,
                'status', result.status,
                'severity', result.severity,
                'rule_effect', result.rule_effect,
                'is_blocking', result.is_blocking,
                'message_i18n', result.message_i18n,
                'details', result.details
            )
            ORDER BY result.sequence_no
        ) FILTER (WHERE result.id IS NOT NULL),
        '[]'::JSONB
    ) AS checks
FROM decision.assessment_candidates AS candidate
LEFT JOIN decision.assessment_check_results AS result
  ON result.organization_id = candidate.organization_id
 AND result.assessment_id = candidate.assessment_id
 AND (
     result.candidate_id = candidate.id
     OR result.candidate_id IS NULL
 )
WHERE shared.tenant_matches(candidate.organization_id)
GROUP BY
    candidate.organization_id,
    candidate.assessment_id,
    candidate.id,
    candidate.sequence_no,
    candidate.candidate_type,
    candidate.active_ingredient_id,
    candidate.biological_agent_id,
    candidate.control_action_id,
    candidate.application_mode,
    candidate.decision,
    candidate.score,
    candidate.summary_i18n;

GRANT SELECT
    ON tenant.application_history_view,
       decision.assessment_status_view,
       decision.assessment_candidate_view
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '037_v2_assessment_rls_grants_views',
    'Forced RLS, least privilege and operational assessment views'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
