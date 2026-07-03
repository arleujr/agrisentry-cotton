-- AgriSentry - Cotton
-- V2 Part 2 / Migration 010
-- Foundation: extensions, schemas, roles, shared types, sources and releases
--
-- Preconditions:
--   1. V1 migration 001_initial.sql has been applied.
--   2. The database image provides PostGIS.
--   3. Run with a migration role allowed to create extensions, schemas and roles.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS postgis;

CREATE SCHEMA IF NOT EXISTS shared;
CREATE SCHEMA IF NOT EXISTS iam;
CREATE SCHEMA IF NOT EXISTS catalog;
CREATE SCHEMA IF NOT EXISTS agronomy;
CREATE SCHEMA IF NOT EXISTS tenant;
CREATE SCHEMA IF NOT EXISTS spatial;
CREATE SCHEMA IF NOT EXISTS decision;
CREATE SCHEMA IF NOT EXISTS knowledge;
CREATE SCHEMA IF NOT EXISTS integration;
CREATE SCHEMA IF NOT EXISTS audit;

COMMENT ON SCHEMA shared IS
    'Cross-cutting types, context functions and reusable database utilities.';
COMMENT ON SCHEMA iam IS
    'Identity and access-management facade. V1 identity remains canonical during transition.';
COMMENT ON SCHEMA catalog IS
    'Published genetic, biotechnology, chemical and regulatory catalogs.';
COMMENT ON SCHEMA agronomy IS
    'Biological targets, phenology, thresholds and integrated-control knowledge.';
COMMENT ON SCHEMA tenant IS
    'Private organization-scoped operational data.';
COMMENT ON SCHEMA spatial IS
    'PostGIS functions and spatial entities.';
COMMENT ON SCHEMA decision IS
    'Asynchronous jobs, assessments and deterministic decision outputs.';
COMMENT ON SCHEMA knowledge IS
    'Educational articles, media and visual phenological guides.';
COMMENT ON SCHEMA integration IS
    'External sources, import batches, transactional outbox and migration bridges.';
COMMENT ON SCHEMA audit IS
    'Immutable operational, technical-review and schema audit records.';

-- -------------------------------------------------------------------------
-- Runtime roles. These are group roles; production login credentials are
-- created and managed outside this migration.
-- -------------------------------------------------------------------------

DO $roles$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'agrisentry_runtime') THEN
        EXECUTE
            'CREATE ROLE agrisentry_runtime NOLOGIN NOSUPERUSER NOCREATEDB '
            'NOCREATEROLE NOREPLICATION NOBYPASSRLS';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'agrisentry_worker') THEN
        EXECUTE
            'CREATE ROLE agrisentry_worker NOLOGIN NOSUPERUSER NOCREATEDB '
            'NOCREATEROLE NOREPLICATION NOBYPASSRLS';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'agrisentry_catalog_editor') THEN
        EXECUTE
            'CREATE ROLE agrisentry_catalog_editor NOLOGIN NOSUPERUSER NOCREATEDB '
            'NOCREATEROLE NOREPLICATION NOBYPASSRLS';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'agrisentry_admin') THEN
        EXECUTE
            'CREATE ROLE agrisentry_admin NOLOGIN NOSUPERUSER NOCREATEDB '
            'NOCREATEROLE NOREPLICATION NOBYPASSRLS';
    END IF;
END;
$roles$;

-- -------------------------------------------------------------------------
-- Shared domain and infrastructure types
-- -------------------------------------------------------------------------

DO $types$
BEGIN
    IF to_regtype('shared.locale_tag') IS NULL THEN
        EXECUTE $ddl$
            CREATE DOMAIN shared.locale_tag AS VARCHAR(35)
            CHECK (
                VALUE = btrim(VALUE)
                AND VALUE ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.publication_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.publication_status AS ENUM (
                'DRAFT',
                'UNDER_REVIEW',
                'APPROVED',
                'PUBLISHED',
                'RETIRED',
                'REJECTED'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.source_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.source_type AS ENUM (
                'REGULATORY',
                'REGISTRANT',
                'INDUSTRY',
                'RESEARCH',
                'UNIVERSITY',
                'INTERNAL',
                'OTHER'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.authority_level') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.authority_level AS ENUM (
                'REGULATORY',
                'REGISTRANT_STEWARDSHIP',
                'INDUSTRY_PROGRAM',
                'TECHNICAL_GUIDELINE',
                'RESEARCH_RECOMMENDATION',
                'INTERNAL_POLICY'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.import_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.import_status AS ENUM (
                'PENDING',
                'RUNNING',
                'SUCCEEDED',
                'PARTIAL',
                'FAILED',
                'CANCELED'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.outbox_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.outbox_status AS ENUM (
                'PENDING',
                'CLAIMED',
                'PUBLISHED',
                'FAILED',
                'DEAD_LETTER'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.job_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.job_status AS ENUM (
                'PENDING',
                'QUEUED',
                'RUNNING',
                'RETRYING',
                'COMPLETED',
                'FAILED',
                'CANCELED',
                'EXPIRED'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.job_attempt_status') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.job_attempt_status AS ENUM (
                'RUNNING',
                'SUCCEEDED',
                'FAILED',
                'TIMED_OUT',
                'CANCELED'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.actor_type') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.actor_type AS ENUM (
                'USER',
                'SERVICE',
                'SYSTEM',
                'GUEST'
            )
        $ddl$;
    END IF;

    IF to_regtype('shared.audit_action') IS NULL THEN
        EXECUTE $ddl$
            CREATE TYPE shared.audit_action AS ENUM (
                'CREATE',
                'UPDATE',
                'DELETE',
                'PUBLISH',
                'RETIRE',
                'LOGIN',
                'ACCESS_DENIED',
                'JOB_TRANSITION',
                'IMPORT',
                'EXPORT'
            )
        $ddl$;
    END IF;
END;
$types$;

-- -------------------------------------------------------------------------
-- Shared functions
-- -------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION shared.is_valid_i18n_text(
    value JSONB,
    allow_empty_object BOOLEAN DEFAULT FALSE
)
RETURNS BOOLEAN
LANGUAGE plpgsql
IMMUTABLE
PARALLEL SAFE
AS $$
BEGIN
    IF value IS NULL OR jsonb_typeof(value) <> 'object' THEN
        RETURN FALSE;
    END IF;

    IF NOT allow_empty_object AND value = '{}'::JSONB THEN
        RETURN FALSE;
    END IF;

    RETURN NOT EXISTS (
        SELECT 1
        FROM jsonb_each(value) AS item(locale, translated_value)
        WHERE item.locale !~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'
           OR jsonb_typeof(item.translated_value) <> 'string'
           OR btrim(item.translated_value #>> '{}') = ''
    );
END;
$$;

CREATE OR REPLACE FUNCTION shared.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION shared.prevent_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        '%.% is append-only',
        TG_TABLE_SCHEMA,
        TG_TABLE_NAME
        USING ERRCODE = '55000';
END;
$$;

CREATE OR REPLACE FUNCTION shared.current_organization_id()
RETURNS UUID
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
    SELECT NULLIF(current_setting('app.organization_id', TRUE), '')::UUID
$$;

CREATE OR REPLACE FUNCTION shared.current_user_id()
RETURNS UUID
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
    SELECT NULLIF(current_setting('app.user_id', TRUE), '')::UUID
$$;

CREATE OR REPLACE FUNCTION shared.current_request_id()
RETURNS TEXT
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
    SELECT NULLIF(current_setting('app.request_id', TRUE), '')
$$;

CREATE OR REPLACE FUNCTION shared.current_correlation_id()
RETURNS TEXT
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
    SELECT NULLIF(current_setting('app.correlation_id', TRUE), '')
$$;

CREATE OR REPLACE FUNCTION shared.current_actor_type()
RETURNS shared.actor_type
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
    SELECT NULLIF(current_setting('app.actor_type', TRUE), '')::shared.actor_type
$$;

CREATE OR REPLACE FUNCTION shared.tenant_matches(candidate_organization_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
PARALLEL SAFE
AS $$
    SELECT
        candidate_organization_id IS NOT NULL
        AND candidate_organization_id = shared.current_organization_id()
$$;

CREATE OR REPLACE FUNCTION shared.set_request_context(
    p_organization_id UUID,
    p_user_id UUID,
    p_request_id TEXT,
    p_correlation_id TEXT,
    p_actor_type shared.actor_type
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM set_config(
        'app.organization_id',
        COALESCE(p_organization_id::TEXT, ''),
        TRUE
    );
    PERFORM set_config(
        'app.user_id',
        COALESCE(p_user_id::TEXT, ''),
        TRUE
    );
    PERFORM set_config(
        'app.request_id',
        COALESCE(p_request_id, ''),
        TRUE
    );
    PERFORM set_config(
        'app.correlation_id',
        COALESCE(p_correlation_id, ''),
        TRUE
    );
    PERFORM set_config(
        'app.actor_type',
        COALESCE(p_actor_type::TEXT, ''),
        TRUE
    );
END;
$$;

-- -------------------------------------------------------------------------
-- Migration ledger
-- -------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS audit.schema_migrations (
    version             VARCHAR(100) PRIMARY KEY,
    description         TEXT NOT NULL,
    checksum_sha256     VARCHAR(64),
    applied_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    applied_by          NAME NOT NULL DEFAULT CURRENT_USER,

    CONSTRAINT ck_schema_migrations_version
        CHECK (btrim(version) <> ''),
    CONSTRAINT ck_schema_migrations_description
        CHECK (btrim(description) <> ''),
    CONSTRAINT ck_schema_migrations_checksum
        CHECK (
            checksum_sha256 IS NULL
            OR checksum_sha256 ~ '^[0-9a-f]{64}$'
        )
);

-- -------------------------------------------------------------------------
-- External technical sources and import batches
-- -------------------------------------------------------------------------

CREATE TABLE integration.data_sources (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code                VARCHAR(100) NOT NULL,
    names_i18n          JSONB NOT NULL,
    descriptions_i18n   JSONB,
    source_type         shared.source_type NOT NULL,
    authority_level     shared.authority_level NOT NULL,
    jurisdiction_code   VARCHAR(32),
    base_url            TEXT,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_data_sources_jurisdiction
        FOREIGN KEY (jurisdiction_code)
        REFERENCES mipd.jurisdictions (code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_data_sources_code
        CHECK (code ~ '^[A-Z0-9][A-Z0-9_.-]*$'),
    CONSTRAINT ck_data_sources_names_i18n
        CHECK (shared.is_valid_i18n_text(names_i18n)),
    CONSTRAINT ck_data_sources_descriptions_i18n
        CHECK (
            descriptions_i18n IS NULL
            OR shared.is_valid_i18n_text(descriptions_i18n)
        ),
    CONSTRAINT ck_data_sources_base_url
        CHECK (
            base_url IS NULL
            OR base_url ~ '^https?://'
        )
);

CREATE UNIQUE INDEX uq_data_sources_code_ci
    ON integration.data_sources (lower(code));

CREATE TABLE integration.source_documents (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    data_source_id       UUID NOT NULL,
    external_identifier  VARCHAR(255),
    titles_i18n          JSONB NOT NULL,
    canonical_url        TEXT,
    media_type           VARCHAR(100),
    published_at         TIMESTAMPTZ,
    retrieved_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    content_hash_sha256  VARCHAR(64) NOT NULL,
    metadata             JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_source_documents_source
        FOREIGN KEY (data_source_id)
        REFERENCES integration.data_sources (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT ck_source_documents_external_identifier
        CHECK (
            external_identifier IS NULL
            OR btrim(external_identifier) <> ''
        ),
    CONSTRAINT ck_source_documents_titles_i18n
        CHECK (shared.is_valid_i18n_text(titles_i18n)),
    CONSTRAINT ck_source_documents_canonical_url
        CHECK (
            canonical_url IS NULL
            OR canonical_url ~ '^https?://'
        ),
    CONSTRAINT ck_source_documents_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_source_documents_metadata
        CHECK (jsonb_typeof(metadata) = 'object'),
    CONSTRAINT uq_source_documents_version
        UNIQUE (
            data_source_id,
            external_identifier,
            content_hash_sha256
        )
);

CREATE INDEX ix_source_documents_source_published
    ON integration.source_documents (
        data_source_id,
        published_at DESC NULLS LAST
    );

CREATE TABLE integration.import_batches (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    data_source_id        UUID NOT NULL,
    status                shared.import_status NOT NULL DEFAULT 'PENDING',
    source_version        VARCHAR(255),
    content_hash_sha256   VARCHAR(64),
    started_at            TIMESTAMPTZ,
    finished_at           TIMESTAMPTZ,
    total_records         INTEGER NOT NULL DEFAULT 0,
    accepted_records      INTEGER NOT NULL DEFAULT 0,
    rejected_records      INTEGER NOT NULL DEFAULT 0,
    warning_records       INTEGER NOT NULL DEFAULT 0,
    error_summary         JSONB,
    initiated_by          UUID,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_import_batches_source
        FOREIGN KEY (data_source_id)
        REFERENCES integration.data_sources (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_import_batches_initiated_by
        FOREIGN KEY (initiated_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_import_batches_source_version
        CHECK (
            source_version IS NULL
            OR btrim(source_version) <> ''
        ),
    CONSTRAINT ck_import_batches_hash
        CHECK (
            content_hash_sha256 IS NULL
            OR content_hash_sha256 ~ '^[0-9a-f]{64}$'
        ),
    CONSTRAINT ck_import_batches_counts
        CHECK (
            total_records >= 0
            AND accepted_records >= 0
            AND rejected_records >= 0
            AND warning_records >= 0
            AND accepted_records + rejected_records <= total_records
        ),
    CONSTRAINT ck_import_batches_time
        CHECK (
            finished_at IS NULL
            OR (
                started_at IS NOT NULL
                AND finished_at >= started_at
            )
        ),
    CONSTRAINT ck_import_batches_error_summary
        CHECK (
            error_summary IS NULL
            OR jsonb_typeof(error_summary) = 'object'
        )
);

CREATE INDEX ix_import_batches_source_status
    ON integration.import_batches (
        data_source_id,
        status,
        created_at DESC
    );

-- -------------------------------------------------------------------------
-- Versioned catalog releases
-- -------------------------------------------------------------------------

CREATE TABLE catalog.catalog_releases (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    release_key           VARCHAR(100) NOT NULL,
    version               VARCHAR(100) NOT NULL,
    status                shared.publication_status NOT NULL DEFAULT 'DRAFT',
    data_as_of            TIMESTAMPTZ,
    content_hash_sha256   VARCHAR(64) NOT NULL,
    previous_release_id   UUID,
    notes_i18n            JSONB,
    created_by            UUID,
    reviewed_by           UUID,
    published_by          UUID,
    reviewed_at           TIMESTAMPTZ,
    published_at          TIMESTAMPTZ,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_catalog_releases_previous
        FOREIGN KEY (previous_release_id)
        REFERENCES catalog.catalog_releases (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_catalog_releases_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_catalog_releases_reviewed_by
        FOREIGN KEY (reviewed_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_catalog_releases_published_by
        FOREIGN KEY (published_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_catalog_releases_key
        CHECK (release_key ~ '^[a-z0-9][a-z0-9._-]*$'),
    CONSTRAINT ck_catalog_releases_version
        CHECK (btrim(version) <> ''),
    CONSTRAINT ck_catalog_releases_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_catalog_releases_notes
        CHECK (
            notes_i18n IS NULL
            OR shared.is_valid_i18n_text(notes_i18n)
        ),
    CONSTRAINT ck_catalog_releases_publication
        CHECK (
            status <> 'PUBLISHED'
            OR (
                published_at IS NOT NULL
                AND published_by IS NOT NULL
                AND reviewed_at IS NOT NULL
                AND reviewed_by IS NOT NULL
            )
        ),
    CONSTRAINT uq_catalog_releases_key_version
        UNIQUE (release_key, version),
    CONSTRAINT uq_catalog_releases_key_id
        UNIQUE (release_key, id)
);

CREATE INDEX ix_catalog_releases_status
    ON catalog.catalog_releases (
        release_key,
        status,
        published_at DESC NULLS LAST
    );

CREATE TABLE catalog.published_catalogs (
    release_key      VARCHAR(100) PRIMARY KEY,
    release_id       UUID NOT NULL UNIQUE,
    switched_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    switched_by      UUID,

    CONSTRAINT fk_published_catalogs_release
        FOREIGN KEY (release_key, release_id)
        REFERENCES catalog.catalog_releases (release_key, id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_published_catalogs_switched_by
        FOREIGN KEY (switched_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL
);

CREATE OR REPLACE FUNCTION catalog.assert_published_catalog_pointer()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM catalog.catalog_releases AS release
        WHERE release.id = NEW.release_id
          AND release.release_key = NEW.release_key
          AND release.status = 'PUBLISHED'
    ) THEN
        RAISE EXCEPTION
            'Catalog release % for key % is not PUBLISHED',
            NEW.release_id,
            NEW.release_key
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_published_catalogs_require_published
BEFORE INSERT OR UPDATE
ON catalog.published_catalogs
FOR EACH ROW
EXECUTE FUNCTION catalog.assert_published_catalog_pointer();

CREATE VIEW catalog.current_published_catalogs
WITH (security_barrier = TRUE)
AS
SELECT
    pointer.release_key,
    release.id AS release_id,
    release.version,
    release.data_as_of,
    release.content_hash_sha256,
    release.published_at,
    pointer.switched_at
FROM catalog.published_catalogs AS pointer
JOIN catalog.catalog_releases AS release
  ON release.id = pointer.release_id
 AND release.release_key = pointer.release_key
WHERE release.status = 'PUBLISHED';

-- -------------------------------------------------------------------------
-- Technical review ledger
-- -------------------------------------------------------------------------

CREATE TABLE audit.technical_reviews (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    entity_schema        NAME NOT NULL,
    entity_type          VARCHAR(100) NOT NULL,
    entity_id            UUID NOT NULL,
    revision_number      INTEGER NOT NULL,
    decision             shared.publication_status NOT NULL,
    source_document_id   UUID,
    reviewer_id          UUID,
    reviewed_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes_i18n           JSONB,
    content_hash_sha256  VARCHAR(64) NOT NULL,

    CONSTRAINT fk_technical_reviews_source_document
        FOREIGN KEY (source_document_id)
        REFERENCES integration.source_documents (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_technical_reviews_reviewer
        FOREIGN KEY (reviewer_id)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_technical_reviews_entity_type
        CHECK (btrim(entity_type) <> ''),
    CONSTRAINT ck_technical_reviews_revision
        CHECK (revision_number > 0),
    CONSTRAINT ck_technical_reviews_notes
        CHECK (
            notes_i18n IS NULL
            OR shared.is_valid_i18n_text(notes_i18n)
        ),
    CONSTRAINT ck_technical_reviews_hash
        CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT uq_technical_reviews_entity_revision
        UNIQUE (
            entity_schema,
            entity_type,
            entity_id,
            revision_number,
            decision
        )
);

-- -------------------------------------------------------------------------
-- Updated-at triggers
-- -------------------------------------------------------------------------

CREATE TRIGGER trg_data_sources_updated_at
BEFORE UPDATE ON integration.data_sources
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_import_batches_updated_at
BEFORE UPDATE ON integration.import_batches
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_catalog_releases_updated_at
BEFORE UPDATE ON catalog.catalog_releases
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

-- -------------------------------------------------------------------------
-- Least-privilege schema visibility
-- -------------------------------------------------------------------------

REVOKE ALL ON SCHEMA shared FROM PUBLIC;
REVOKE ALL ON SCHEMA iam FROM PUBLIC;
REVOKE ALL ON SCHEMA catalog FROM PUBLIC;
REVOKE ALL ON SCHEMA agronomy FROM PUBLIC;
REVOKE ALL ON SCHEMA tenant FROM PUBLIC;
REVOKE ALL ON SCHEMA spatial FROM PUBLIC;
REVOKE ALL ON SCHEMA decision FROM PUBLIC;
REVOKE ALL ON SCHEMA knowledge FROM PUBLIC;
REVOKE ALL ON SCHEMA integration FROM PUBLIC;
REVOKE ALL ON SCHEMA audit FROM PUBLIC;

GRANT USAGE ON SCHEMA shared
    TO agrisentry_runtime, agrisentry_worker,
       agrisentry_catalog_editor, agrisentry_admin;

GRANT USAGE ON SCHEMA iam, catalog, agronomy, tenant, spatial,
    decision, knowledge, integration, audit
    TO agrisentry_admin;

GRANT USAGE ON SCHEMA catalog, agronomy, knowledge, integration
    TO agrisentry_catalog_editor;

GRANT USAGE ON SCHEMA catalog, agronomy, knowledge, tenant,
    spatial, decision, integration, audit
    TO agrisentry_runtime, agrisentry_worker;

GRANT EXECUTE ON FUNCTION shared.current_organization_id()
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;
GRANT EXECUTE ON FUNCTION shared.current_user_id()
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;
GRANT EXECUTE ON FUNCTION shared.current_request_id()
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;
GRANT EXECUTE ON FUNCTION shared.current_correlation_id()
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;
GRANT EXECUTE ON FUNCTION shared.current_actor_type()
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;
GRANT EXECUTE ON FUNCTION shared.tenant_matches(UUID)
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;
GRANT EXECUTE ON FUNCTION shared.set_request_context(
    UUID, UUID, TEXT, TEXT, shared.actor_type
)
    TO agrisentry_runtime, agrisentry_worker, agrisentry_admin;

GRANT SELECT ON catalog.current_published_catalogs
    TO agrisentry_runtime, agrisentry_worker, agrisentry_catalog_editor,
       agrisentry_admin;

GRANT SELECT, INSERT, UPDATE, DELETE
    ON integration.data_sources,
       integration.source_documents,
       integration.import_batches,
       catalog.catalog_releases,
       catalog.published_catalogs,
       audit.technical_reviews
    TO agrisentry_catalog_editor, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '010_v2_foundation_extensions_schemas',
    'V2 extensions, schemas, roles, shared context, sources and versioned catalog releases'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
