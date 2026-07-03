-- AgriSentry - Cotton
-- V2 Part 2 / Migration 011
-- Durable asynchronous foundation: jobs, attempts, idempotency, outbox and audit

BEGIN;

-- -------------------------------------------------------------------------
-- Durable jobs
-- -------------------------------------------------------------------------

CREATE TABLE decision.jobs (
    organization_id      UUID NOT NULL,
    id                   UUID NOT NULL DEFAULT gen_random_uuid(),
    job_type             VARCHAR(100) NOT NULL,
    status               shared.job_status NOT NULL DEFAULT 'PENDING',
    priority             SMALLINT NOT NULL DEFAULT 100,
    payload              JSONB NOT NULL,
    payload_hash_sha256  VARCHAR(64) NOT NULL,
    correlation_id       TEXT,
    causation_id         TEXT,
    attempts             SMALLINT NOT NULL DEFAULT 0,
    max_attempts         SMALLINT NOT NULL DEFAULT 5,
    available_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    queued_at            TIMESTAMPTZ,
    started_at           TIMESTAMPTZ,
    completed_at         TIMESTAMPTZ,
    locked_at            TIMESTAMPTZ,
    locked_by            VARCHAR(200),
    result_reference     JSONB,
    error_code           VARCHAR(100),
    error_message        TEXT,
    created_by           UUID,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_jobs
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_jobs_organization
        FOREIGN KEY (organization_id)
        REFERENCES mipd.organizations (id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_jobs_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_jobs_type
        CHECK (job_type ~ '^[a-z][a-z0-9._-]*$'),
    CONSTRAINT ck_jobs_priority
        CHECK (priority BETWEEN 0 AND 1000),
    CONSTRAINT ck_jobs_payload
        CHECK (jsonb_typeof(payload) = 'object'),
    CONSTRAINT ck_jobs_payload_hash
        CHECK (payload_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_jobs_attempts
        CHECK (
            attempts >= 0
            AND max_attempts > 0
            AND attempts <= max_attempts
        ),
    CONSTRAINT ck_jobs_time_order
        CHECK (
            (started_at IS NULL OR started_at >= created_at)
            AND (completed_at IS NULL OR completed_at >= created_at)
            AND (
                completed_at IS NULL
                OR started_at IS NULL
                OR completed_at >= started_at
            )
        ),
    CONSTRAINT ck_jobs_result_reference
        CHECK (
            result_reference IS NULL
            OR jsonb_typeof(result_reference) = 'object'
        )
);

CREATE INDEX ix_jobs_dispatch
    ON decision.jobs (
        status,
        priority,
        available_at,
        created_at
    )
    WHERE status IN ('PENDING', 'QUEUED', 'RETRYING');

CREATE INDEX ix_jobs_tenant_status
    ON decision.jobs (
        organization_id,
        status,
        created_at DESC
    );

CREATE INDEX ix_jobs_correlation
    ON decision.jobs (correlation_id)
    WHERE correlation_id IS NOT NULL;

CREATE TABLE decision.job_attempts (
    organization_id   UUID NOT NULL,
    id                UUID NOT NULL DEFAULT gen_random_uuid(),
    job_id            UUID NOT NULL,
    attempt_number    SMALLINT NOT NULL,
    status            shared.job_attempt_status NOT NULL DEFAULT 'RUNNING',
    worker_name       VARCHAR(200),
    started_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at      TIMESTAMPTZ,
    error_code        VARCHAR(100),
    error_message     TEXT,
    error_details     JSONB,
    metrics           JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_job_attempts
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_job_attempts_job
        FOREIGN KEY (organization_id, job_id)
        REFERENCES decision.jobs (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_job_attempts_number
        CHECK (attempt_number > 0),
    CONSTRAINT ck_job_attempts_time
        CHECK (
            completed_at IS NULL
            OR completed_at >= started_at
        ),
    CONSTRAINT ck_job_attempts_error_details
        CHECK (
            error_details IS NULL
            OR jsonb_typeof(error_details) = 'object'
        ),
    CONSTRAINT ck_job_attempts_metrics
        CHECK (jsonb_typeof(metrics) = 'object'),
    CONSTRAINT uq_job_attempts_sequence
        UNIQUE (organization_id, job_id, attempt_number)
);

CREATE INDEX ix_job_attempts_job
    ON decision.job_attempts (
        organization_id,
        job_id,
        attempt_number DESC
    );

CREATE TABLE decision.job_state_transitions (
    organization_id   UUID NOT NULL,
    id                UUID NOT NULL DEFAULT gen_random_uuid(),
    job_id            UUID NOT NULL,
    from_status       shared.job_status,
    to_status         shared.job_status NOT NULL,
    reason            TEXT,
    actor_type        shared.actor_type NOT NULL DEFAULT 'SYSTEM',
    worker_name       VARCHAR(200),
    occurred_at       TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_job_state_transitions
        PRIMARY KEY (organization_id, id),
    CONSTRAINT fk_job_state_transitions_job
        FOREIGN KEY (organization_id, job_id)
        REFERENCES decision.jobs (organization_id, id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_job_state_transition_change
        CHECK (
            from_status IS NULL
            OR from_status <> to_status
        )
);

CREATE INDEX ix_job_state_transitions_job
    ON decision.job_state_transitions (
        organization_id,
        job_id,
        occurred_at
    );

CREATE TABLE decision.idempotency_keys (
    organization_id      UUID NOT NULL,
    scope                VARCHAR(100) NOT NULL,
    idempotency_key      VARCHAR(200) NOT NULL,
    request_hash_sha256  VARCHAR(64) NOT NULL,
    resource_type        VARCHAR(100),
    resource_id          UUID,
    response_status      SMALLINT,
    response_body        JSONB,
    expires_at           TIMESTAMPTZ NOT NULL,
    created_by           UUID,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_idempotency_keys
        PRIMARY KEY (
            organization_id,
            scope,
            idempotency_key
        ),
    CONSTRAINT fk_idempotency_keys_organization
        FOREIGN KEY (organization_id)
        REFERENCES mipd.organizations (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_idempotency_keys_created_by
        FOREIGN KEY (created_by)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_idempotency_keys_scope
        CHECK (scope ~ '^[a-z][a-z0-9._-]*$'),
    CONSTRAINT ck_idempotency_keys_key
        CHECK (btrim(idempotency_key) <> ''),
    CONSTRAINT ck_idempotency_keys_hash
        CHECK (request_hash_sha256 ~ '^[0-9a-f]{64}$'),
    CONSTRAINT ck_idempotency_keys_response_status
        CHECK (
            response_status IS NULL
            OR response_status BETWEEN 100 AND 599
        ),
    CONSTRAINT ck_idempotency_keys_response_body
        CHECK (
            response_body IS NULL
            OR jsonb_typeof(response_body) IN ('object', 'array')
        ),
    CONSTRAINT ck_idempotency_keys_expiry
        CHECK (expires_at > created_at)
);

CREATE INDEX ix_idempotency_keys_expiry
    ON decision.idempotency_keys (expires_at);

-- -------------------------------------------------------------------------
-- Transactional outbox
-- -------------------------------------------------------------------------

CREATE TABLE integration.outbox_events (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id      UUID,
    aggregate_type       VARCHAR(100) NOT NULL,
    aggregate_id         UUID NOT NULL,
    event_type           VARCHAR(150) NOT NULL,
    event_version        SMALLINT NOT NULL DEFAULT 1,
    payload              JSONB NOT NULL,
    headers              JSONB NOT NULL DEFAULT '{}'::JSONB,
    status               shared.outbox_status NOT NULL DEFAULT 'PENDING',
    deduplication_key    VARCHAR(255),
    correlation_id       TEXT,
    causation_id         TEXT,
    available_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    claimed_at           TIMESTAMPTZ,
    claimed_by           VARCHAR(200),
    published_at         TIMESTAMPTZ,
    attempts             SMALLINT NOT NULL DEFAULT 0,
    max_attempts         SMALLINT NOT NULL DEFAULT 10,
    last_error           TEXT,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_outbox_events_organization
        FOREIGN KEY (organization_id)
        REFERENCES mipd.organizations (id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT ck_outbox_events_aggregate_type
        CHECK (aggregate_type ~ '^[a-z][a-z0-9._-]*$'),
    CONSTRAINT ck_outbox_events_event_type
        CHECK (event_type ~ '^[a-z][a-z0-9._-]*$'),
    CONSTRAINT ck_outbox_events_version
        CHECK (event_version > 0),
    CONSTRAINT ck_outbox_events_payload
        CHECK (jsonb_typeof(payload) = 'object'),
    CONSTRAINT ck_outbox_events_headers
        CHECK (jsonb_typeof(headers) = 'object'),
    CONSTRAINT ck_outbox_events_attempts
        CHECK (
            attempts >= 0
            AND max_attempts > 0
            AND attempts <= max_attempts
        ),
    CONSTRAINT ck_outbox_events_publication_time
        CHECK (
            published_at IS NULL
            OR published_at >= created_at
        )
);

CREATE UNIQUE INDEX uq_outbox_events_deduplication_key
    ON integration.outbox_events (deduplication_key)
    WHERE deduplication_key IS NOT NULL;

CREATE INDEX ix_outbox_events_dispatch
    ON integration.outbox_events (
        status,
        available_at,
        created_at
    )
    WHERE status IN ('PENDING', 'FAILED');

CREATE INDEX ix_outbox_events_tenant
    ON integration.outbox_events (
        organization_id,
        created_at DESC
    )
    WHERE organization_id IS NOT NULL;

CREATE VIEW integration.outbox_dispatch_queue
WITH (security_barrier = TRUE)
AS
SELECT
    id,
    organization_id,
    aggregate_type,
    aggregate_id,
    event_type,
    event_version,
    payload,
    headers,
    correlation_id,
    causation_id,
    attempts,
    max_attempts,
    available_at,
    created_at
FROM integration.outbox_events
WHERE status IN ('PENDING', 'FAILED')
  AND attempts < max_attempts
  AND available_at <= CURRENT_TIMESTAMP;

-- -------------------------------------------------------------------------
-- Immutable operational audit
-- -------------------------------------------------------------------------

CREATE TABLE audit.events (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organization_id   UUID,
    occurred_at       TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    actor_type        shared.actor_type NOT NULL,
    actor_user_id     UUID,
    action            shared.audit_action NOT NULL,
    resource_schema   NAME NOT NULL,
    resource_type     VARCHAR(100) NOT NULL,
    resource_id       UUID,
    request_id        TEXT,
    correlation_id    TEXT,
    ip_address        INET,
    user_agent        TEXT,
    before_state      JSONB,
    after_state       JSONB,
    metadata          JSONB NOT NULL DEFAULT '{}'::JSONB,

    CONSTRAINT fk_audit_events_organization
        FOREIGN KEY (organization_id)
        REFERENCES mipd.organizations (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT fk_audit_events_actor
        FOREIGN KEY (actor_user_id)
        REFERENCES mipd.users (id)
        ON UPDATE CASCADE
        ON DELETE SET NULL,
    CONSTRAINT ck_audit_events_resource_type
        CHECK (btrim(resource_type) <> ''),
    CONSTRAINT ck_audit_events_before_state
        CHECK (
            before_state IS NULL
            OR jsonb_typeof(before_state) = 'object'
        ),
    CONSTRAINT ck_audit_events_after_state
        CHECK (
            after_state IS NULL
            OR jsonb_typeof(after_state) = 'object'
        ),
    CONSTRAINT ck_audit_events_metadata
        CHECK (jsonb_typeof(metadata) = 'object')
);

CREATE INDEX ix_audit_events_tenant_time
    ON audit.events (
        organization_id,
        occurred_at DESC
    )
    WHERE organization_id IS NOT NULL;

CREATE INDEX ix_audit_events_resource
    ON audit.events (
        resource_schema,
        resource_type,
        resource_id,
        occurred_at DESC
    );

CREATE INDEX ix_audit_events_correlation
    ON audit.events (correlation_id)
    WHERE correlation_id IS NOT NULL;

-- -------------------------------------------------------------------------
-- Job transition trigger
-- -------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION decision.record_job_state_transition()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, shared, decision
AS $$
DECLARE
    previous_status shared.job_status;
BEGIN
    IF TG_OP = 'INSERT' THEN
        previous_status := NULL;
    ELSE
        previous_status := OLD.status;

        IF NEW.status = OLD.status THEN
            RETURN NEW;
        END IF;
    END IF;

    INSERT INTO decision.job_state_transitions (
        organization_id,
        job_id,
        from_status,
        to_status,
        actor_type,
        worker_name
    )
    VALUES (
        NEW.organization_id,
        NEW.id,
        previous_status,
        NEW.status,
        COALESCE(shared.current_actor_type(), 'SYSTEM'),
        NEW.locked_by
    );

    RETURN NEW;
END;
$$;

ALTER FUNCTION decision.record_job_state_transition()
    OWNER TO agrisentry_admin;

REVOKE ALL
    ON FUNCTION decision.record_job_state_transition()
    FROM PUBLIC;

CREATE TRIGGER trg_jobs_state_transition
AFTER INSERT OR UPDATE OF status
ON decision.jobs
FOR EACH ROW
EXECUTE FUNCTION decision.record_job_state_transition();

-- -------------------------------------------------------------------------
-- Mutation and updated-at triggers
-- -------------------------------------------------------------------------

CREATE TRIGGER trg_jobs_updated_at
BEFORE UPDATE ON decision.jobs
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_job_attempts_updated_at
BEFORE UPDATE ON decision.job_attempts
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_idempotency_keys_updated_at
BEFORE UPDATE ON decision.idempotency_keys
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_outbox_events_updated_at
BEFORE UPDATE ON integration.outbox_events
FOR EACH ROW EXECUTE FUNCTION shared.set_updated_at();

CREATE TRIGGER trg_job_state_transitions_append_only
BEFORE UPDATE OR DELETE ON decision.job_state_transitions
FOR EACH ROW EXECUTE FUNCTION shared.prevent_mutation();

CREATE TRIGGER trg_audit_events_append_only
BEFORE UPDATE OR DELETE ON audit.events
FOR EACH ROW EXECUTE FUNCTION shared.prevent_mutation();

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '011_v2_async_outbox_jobs_audit',
    'Durable jobs, attempts, state transitions, idempotency, transactional outbox and immutable audit'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
