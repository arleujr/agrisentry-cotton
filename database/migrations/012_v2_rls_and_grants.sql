-- AgriSentry - Cotton
-- V2 Part 2 / Migration 012
-- Multi-tenant Row-Level Security and least-privilege grants

BEGIN;

-- -------------------------------------------------------------------------
-- RLS activation
-- -------------------------------------------------------------------------

ALTER TABLE decision.jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.jobs FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.job_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.job_attempts FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.job_state_transitions ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.job_state_transitions FORCE ROW LEVEL SECURITY;

ALTER TABLE decision.idempotency_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE decision.idempotency_keys FORCE ROW LEVEL SECURITY;

ALTER TABLE integration.outbox_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE integration.outbox_events FORCE ROW LEVEL SECURITY;

ALTER TABLE audit.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit.events FORCE ROW LEVEL SECURITY;

-- -------------------------------------------------------------------------
-- API/runtime policies
-- -------------------------------------------------------------------------

CREATE POLICY jobs_runtime_select
ON decision.jobs
FOR SELECT
TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY jobs_runtime_insert
ON decision.jobs
FOR INSERT
TO agrisentry_runtime
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY job_attempts_runtime_select
ON decision.job_attempts
FOR SELECT
TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY job_transitions_runtime_select
ON decision.job_state_transitions
FOR SELECT
TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY idempotency_runtime_all
ON decision.idempotency_keys
FOR ALL
TO agrisentry_runtime
USING (shared.tenant_matches(organization_id))
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY outbox_runtime_insert
ON integration.outbox_events
FOR INSERT
TO agrisentry_runtime
WITH CHECK (shared.tenant_matches(organization_id));

CREATE POLICY audit_runtime_select
ON audit.events
FOR SELECT
TO agrisentry_runtime
USING (shared.tenant_matches(organization_id));

CREATE POLICY audit_runtime_insert
ON audit.events
FOR INSERT
TO agrisentry_runtime
WITH CHECK (shared.tenant_matches(organization_id));

-- -------------------------------------------------------------------------
-- Worker policies
-- Worker context is restored per job, but the worker role is allowed to
-- dispatch and transition rows across tenants.
-- -------------------------------------------------------------------------

CREATE POLICY jobs_worker_all
ON decision.jobs
FOR ALL
TO agrisentry_worker
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY job_attempts_worker_all
ON decision.job_attempts
FOR ALL
TO agrisentry_worker
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY job_transitions_worker_all
ON decision.job_state_transitions
FOR ALL
TO agrisentry_worker
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY idempotency_worker_select
ON decision.idempotency_keys
FOR SELECT
TO agrisentry_worker
USING (TRUE);

CREATE POLICY outbox_worker_all
ON integration.outbox_events
FOR ALL
TO agrisentry_worker
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY audit_worker_select
ON audit.events
FOR SELECT
TO agrisentry_worker
USING (TRUE);

CREATE POLICY audit_worker_insert
ON audit.events
FOR INSERT
TO agrisentry_worker
WITH CHECK (TRUE);

-- -------------------------------------------------------------------------
-- Administrative policies
-- -------------------------------------------------------------------------

CREATE POLICY jobs_admin_all
ON decision.jobs
FOR ALL
TO agrisentry_admin
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY job_attempts_admin_all
ON decision.job_attempts
FOR ALL
TO agrisentry_admin
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY job_transitions_admin_all
ON decision.job_state_transitions
FOR ALL
TO agrisentry_admin
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY idempotency_admin_all
ON decision.idempotency_keys
FOR ALL
TO agrisentry_admin
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY outbox_admin_all
ON integration.outbox_events
FOR ALL
TO agrisentry_admin
USING (TRUE)
WITH CHECK (TRUE);

CREATE POLICY audit_admin_all
ON audit.events
FOR ALL
TO agrisentry_admin
USING (TRUE)
WITH CHECK (TRUE);

-- -------------------------------------------------------------------------
-- Grants: API runtime
-- -------------------------------------------------------------------------

GRANT SELECT, INSERT
    ON decision.jobs
    TO agrisentry_runtime;

GRANT SELECT
    ON decision.job_attempts,
       decision.job_state_transitions
    TO agrisentry_runtime;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON decision.idempotency_keys
    TO agrisentry_runtime;

GRANT INSERT
    ON integration.outbox_events
    TO agrisentry_runtime;

GRANT SELECT, INSERT
    ON audit.events
    TO agrisentry_runtime;

-- -------------------------------------------------------------------------
-- Grants: Celery worker and outbox dispatcher
-- -------------------------------------------------------------------------

GRANT SELECT, INSERT, UPDATE
    ON decision.jobs,
       decision.job_attempts
    TO agrisentry_worker;

GRANT SELECT
    ON decision.job_state_transitions
    TO agrisentry_worker;

GRANT SELECT
    ON decision.idempotency_keys
    TO agrisentry_worker;

GRANT SELECT, INSERT, UPDATE
    ON integration.outbox_events
    TO agrisentry_worker;

GRANT SELECT
    ON integration.outbox_dispatch_queue
    TO agrisentry_worker;

GRANT SELECT, INSERT
    ON audit.events
    TO agrisentry_worker;

GRANT SELECT
    ON integration.data_sources,
       integration.source_documents,
       integration.import_batches,
       catalog.catalog_releases,
       catalog.published_catalogs,
       catalog.current_published_catalogs
    TO agrisentry_worker;

-- -------------------------------------------------------------------------
-- Grants: administrator
-- -------------------------------------------------------------------------

GRANT SELECT, INSERT, UPDATE, DELETE
    ON ALL TABLES IN SCHEMA decision, integration, audit, catalog
    TO agrisentry_admin;

GRANT SELECT
    ON ALL TABLES IN SCHEMA agronomy, knowledge, tenant, spatial, iam
    TO agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '012_v2_rls_and_grants',
    'Forced RLS policies and least-privilege grants for runtime, worker and administration'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
