-- AgriSentry - Cotton
-- Hotfix: allow V2 runtime roles to resolve objects in the legacy mipd schema.
-- Safe to run more than once.

BEGIN;

GRANT USAGE ON SCHEMA mipd
    TO agrisentry_runtime,
       agrisentry_worker,
       agrisentry_admin;

GRANT SELECT, INSERT, UPDATE
    ON TABLE mipd.fields
    TO agrisentry_runtime;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON TABLE mipd.fields
    TO agrisentry_worker,
       agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '041_v2_mipd_schema_permissions',
    'Grant V2 runtime roles access to the legacy mipd schema and fields table'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
