-- AgriSentry - Cotton
-- V2 Part 4B / Migration 038
-- Atomic outbox claiming and durable job lifecycle for Celery workers.
--
-- Requires V2 Parts 2, 3, 4A.1 and 4A.2.

BEGIN;

CREATE OR REPLACE FUNCTION integration.claim_outbox_events(
    p_worker_name TEXT,
    p_batch_size INTEGER DEFAULT 50
)
RETURNS TABLE (
    id UUID,
    organization_id UUID,
    event_type VARCHAR,
    payload JSONB,
    correlation_id TEXT,
    attempts SMALLINT,
    max_attempts SMALLINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, integration
AS $$
BEGIN
    IF p_worker_name IS NULL OR btrim(p_worker_name) = '' THEN
        RAISE EXCEPTION 'Worker name is required'
            USING ERRCODE = '22023';
    END IF;

    IF p_batch_size < 1 OR p_batch_size > 500 THEN
        RAISE EXCEPTION 'Batch size must be between 1 and 500'
            USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    WITH candidates AS (
        SELECT event.id
        FROM integration.outbox_events AS event
        WHERE event.status IN ('PENDING', 'FAILED')
          AND event.attempts < event.max_attempts
          AND event.available_at <= CURRENT_TIMESTAMP
        ORDER BY event.created_at
        FOR UPDATE SKIP LOCKED
        LIMIT p_batch_size
    )
    UPDATE integration.outbox_events AS event
    SET
        status = 'CLAIMED',
        claimed_at = CURRENT_TIMESTAMP,
        claimed_by = p_worker_name,
        attempts = event.attempts + 1,
        updated_at = CURRENT_TIMESTAMP
    FROM candidates
    WHERE event.id = candidates.id
    RETURNING
        event.id,
        event.organization_id,
        event.event_type,
        event.payload,
        event.correlation_id,
        event.attempts,
        event.max_attempts;
END;
$$;

CREATE OR REPLACE FUNCTION integration.mark_outbox_published(
    p_event_id UUID,
    p_worker_name TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, integration
AS $$
BEGIN
    UPDATE integration.outbox_events
    SET
        status = 'PUBLISHED',
        published_at = CURRENT_TIMESTAMP,
        last_error = NULL,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_event_id
      AND status = 'CLAIMED'
      AND claimed_by = p_worker_name;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Claimed outbox event was not found'
            USING ERRCODE = 'P0002';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION integration.mark_outbox_failed(
    p_event_id UUID,
    p_worker_name TEXT,
    p_error TEXT,
    p_retry_seconds INTEGER DEFAULT 15
)
RETURNS shared.outbox_status
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, integration, shared
AS $$
DECLARE
    next_status shared.outbox_status;
BEGIN
    IF p_retry_seconds < 1 OR p_retry_seconds > 86400 THEN
        RAISE EXCEPTION 'Retry seconds must be between 1 and 86400'
            USING ERRCODE = '22023';
    END IF;

    UPDATE integration.outbox_events
    SET
        status = CASE
            WHEN attempts >= max_attempts THEN 'DEAD_LETTER'::shared.outbox_status
            ELSE 'FAILED'::shared.outbox_status
        END,
        available_at = CASE
            WHEN attempts >= max_attempts THEN available_at
            ELSE CURRENT_TIMESTAMP + make_interval(secs => p_retry_seconds)
        END,
        last_error = left(COALESCE(p_error, 'Unknown dispatch error'), 4000),
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_event_id
      AND status = 'CLAIMED'
      AND claimed_by = p_worker_name
    RETURNING status INTO next_status;

    IF next_status IS NULL THEN
        RAISE EXCEPTION 'Claimed outbox event was not found'
            USING ERRCODE = 'P0002';
    END IF;

    RETURN next_status;
END;
$$;

CREATE OR REPLACE FUNCTION integration.requeue_stale_outbox_claims(
    p_stale_after_seconds INTEGER DEFAULT 120
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, integration
AS $$
DECLARE
    affected INTEGER;
BEGIN
    IF p_stale_after_seconds < 30 OR p_stale_after_seconds > 86400 THEN
        RAISE EXCEPTION 'Stale interval must be between 30 and 86400 seconds'
            USING ERRCODE = '22023';
    END IF;

    UPDATE integration.outbox_events
    SET
        status = CASE
            WHEN attempts >= max_attempts THEN 'DEAD_LETTER'::shared.outbox_status
            ELSE 'FAILED'::shared.outbox_status
        END,
        available_at = CURRENT_TIMESTAMP,
        last_error = 'Stale outbox claim recovered automatically',
        claimed_at = NULL,
        claimed_by = NULL,
        updated_at = CURRENT_TIMESTAMP
    WHERE status = 'CLAIMED'
      AND claimed_at < CURRENT_TIMESTAMP
          - make_interval(secs => p_stale_after_seconds);

    GET DIAGNOSTICS affected = ROW_COUNT;
    RETURN affected;
END;
$$;

CREATE OR REPLACE FUNCTION decision.requeue_stale_jobs(
    p_stale_after_seconds INTEGER DEFAULT 300
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, decision, shared
AS $$
DECLARE
    affected INTEGER := 0;
    target RECORD;
    next_status shared.job_status;
BEGIN
    IF p_stale_after_seconds < 60 OR p_stale_after_seconds > 86400 THEN
        RAISE EXCEPTION 'Stale interval must be between 60 and 86400 seconds'
            USING ERRCODE = '22023';
    END IF;

    FOR target IN
        SELECT
            organization_id,
            id,
            attempts,
            max_attempts,
            locked_by
        FROM decision.jobs
        WHERE status = 'RUNNING'
          AND locked_at < CURRENT_TIMESTAMP
              - make_interval(secs => p_stale_after_seconds)
        FOR UPDATE SKIP LOCKED
    LOOP
        next_status := CASE
            WHEN target.attempts >= target.max_attempts
                THEN 'FAILED'::shared.job_status
            ELSE 'RETRYING'::shared.job_status
        END;

        UPDATE decision.job_attempts
        SET
            status = 'TIMED_OUT',
            completed_at = CURRENT_TIMESTAMP,
            error_code = 'STALE_JOB',
            error_message = 'Worker heartbeat expired',
            updated_at = CURRENT_TIMESTAMP
        WHERE organization_id = target.organization_id
          AND job_id = target.id
          AND attempt_number = target.attempts
          AND status = 'RUNNING';

        UPDATE decision.jobs
        SET
            status = next_status,
            available_at = CURRENT_TIMESTAMP,
            completed_at = CASE
                WHEN next_status = 'FAILED' THEN CURRENT_TIMESTAMP
                ELSE NULL
            END,
            locked_at = NULL,
            locked_by = NULL,
            error_code = 'STALE_JOB',
            error_message = 'Worker heartbeat expired',
            updated_at = CURRENT_TIMESTAMP
        WHERE organization_id = target.organization_id
          AND id = target.id;

        INSERT INTO decision.job_state_transitions (
            organization_id,
            job_id,
            from_status,
            to_status,
            reason,
            actor_type,
            worker_name
        )
        VALUES (
            target.organization_id,
            target.id,
            'RUNNING',
            next_status,
            'Stale worker lock recovered automatically',
            'SYSTEM',
            target.locked_by
        );

        affected := affected + 1;
    END LOOP;

    RETURN affected;
END;
$$;

CREATE OR REPLACE FUNCTION decision.claim_job(
    p_organization_id UUID,
    p_job_id UUID,
    p_worker_name TEXT
)
RETURNS SMALLINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, decision, shared
AS $$
DECLARE
    previous_status shared.job_status;
    next_attempt SMALLINT;
BEGIN
    SELECT status, attempts + 1
    INTO previous_status, next_attempt
    FROM decision.jobs
    WHERE organization_id = p_organization_id
      AND id = p_job_id
      AND status IN ('PENDING', 'QUEUED', 'RETRYING')
      AND available_at <= CURRENT_TIMESTAMP
    FOR UPDATE SKIP LOCKED;

    IF previous_status IS NULL THEN
        RETURN NULL;
    END IF;

    UPDATE decision.jobs
    SET
        status = 'RUNNING',
        attempts = next_attempt,
        queued_at = COALESCE(queued_at, CURRENT_TIMESTAMP),
        started_at = CURRENT_TIMESTAMP,
        completed_at = NULL,
        locked_at = CURRENT_TIMESTAMP,
        locked_by = p_worker_name,
        error_code = NULL,
        error_message = NULL,
        updated_at = CURRENT_TIMESTAMP
    WHERE organization_id = p_organization_id
      AND id = p_job_id;

    INSERT INTO decision.job_attempts (
        organization_id,
        job_id,
        attempt_number,
        status,
        worker_name
    )
    VALUES (
        p_organization_id,
        p_job_id,
        next_attempt,
        'RUNNING',
        p_worker_name
    );

    INSERT INTO decision.job_state_transitions (
        organization_id,
        job_id,
        from_status,
        to_status,
        reason,
        actor_type,
        worker_name
    )
    VALUES (
        p_organization_id,
        p_job_id,
        previous_status,
        'RUNNING',
        'Celery worker claimed durable job',
        'SERVICE',
        p_worker_name
    );

    RETURN next_attempt;
END;
$$;

CREATE OR REPLACE FUNCTION decision.complete_job(
    p_organization_id UUID,
    p_job_id UUID,
    p_worker_name TEXT,
    p_result_reference JSONB
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, decision
AS $$
DECLARE
    current_attempt SMALLINT;
BEGIN
    SELECT attempts
    INTO current_attempt
    FROM decision.jobs
    WHERE organization_id = p_organization_id
      AND id = p_job_id
      AND status = 'RUNNING'
      AND locked_by = p_worker_name
    FOR UPDATE;

    IF current_attempt IS NULL THEN
        RAISE EXCEPTION 'Running job was not found'
            USING ERRCODE = 'P0002';
    END IF;

    UPDATE decision.job_attempts
    SET
        status = 'SUCCEEDED',
        completed_at = CURRENT_TIMESTAMP,
        updated_at = CURRENT_TIMESTAMP
    WHERE organization_id = p_organization_id
      AND job_id = p_job_id
      AND attempt_number = current_attempt;

    UPDATE decision.jobs
    SET
        status = 'COMPLETED',
        completed_at = CURRENT_TIMESTAMP,
        locked_at = NULL,
        locked_by = NULL,
        result_reference = COALESCE(p_result_reference, '{}'::JSONB),
        updated_at = CURRENT_TIMESTAMP
    WHERE organization_id = p_organization_id
      AND id = p_job_id;

    INSERT INTO decision.job_state_transitions (
        organization_id,
        job_id,
        from_status,
        to_status,
        reason,
        actor_type,
        worker_name
    )
    VALUES (
        p_organization_id,
        p_job_id,
        'RUNNING',
        'COMPLETED',
        'Assessment evaluation completed',
        'SERVICE',
        p_worker_name
    );
END;
$$;

CREATE OR REPLACE FUNCTION decision.fail_job(
    p_organization_id UUID,
    p_job_id UUID,
    p_worker_name TEXT,
    p_error_code TEXT,
    p_error_message TEXT,
    p_retry_seconds INTEGER DEFAULT 30
)
RETURNS shared.job_status
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, decision, shared
AS $$
DECLARE
    current_attempt SMALLINT;
    allowed_attempts SMALLINT;
    next_status shared.job_status;
BEGIN
    SELECT attempts, max_attempts
    INTO current_attempt, allowed_attempts
    FROM decision.jobs
    WHERE organization_id = p_organization_id
      AND id = p_job_id
      AND status = 'RUNNING'
      AND locked_by = p_worker_name
    FOR UPDATE;

    IF current_attempt IS NULL THEN
        RAISE EXCEPTION 'Running job was not found'
            USING ERRCODE = 'P0002';
    END IF;

    next_status := CASE
        WHEN current_attempt >= allowed_attempts THEN 'FAILED'::shared.job_status
        ELSE 'RETRYING'::shared.job_status
    END;

    UPDATE decision.job_attempts
    SET
        status = 'FAILED',
        completed_at = CURRENT_TIMESTAMP,
        error_code = left(COALESCE(p_error_code, 'WORKER_ERROR'), 100),
        error_message = left(COALESCE(p_error_message, 'Unknown worker error'), 4000),
        updated_at = CURRENT_TIMESTAMP
    WHERE organization_id = p_organization_id
      AND job_id = p_job_id
      AND attempt_number = current_attempt;

    UPDATE decision.jobs
    SET
        status = next_status,
        available_at = CASE
            WHEN next_status = 'RETRYING'
            THEN CURRENT_TIMESTAMP + make_interval(secs => GREATEST(p_retry_seconds, 1))
            ELSE available_at
        END,
        completed_at = CASE
            WHEN next_status = 'FAILED' THEN CURRENT_TIMESTAMP
            ELSE NULL
        END,
        locked_at = NULL,
        locked_by = NULL,
        error_code = left(COALESCE(p_error_code, 'WORKER_ERROR'), 100),
        error_message = left(COALESCE(p_error_message, 'Unknown worker error'), 4000),
        updated_at = CURRENT_TIMESTAMP
    WHERE organization_id = p_organization_id
      AND id = p_job_id;

    INSERT INTO decision.job_state_transitions (
        organization_id,
        job_id,
        from_status,
        to_status,
        reason,
        actor_type,
        worker_name
    )
    VALUES (
        p_organization_id,
        p_job_id,
        'RUNNING',
        next_status,
        left(COALESCE(p_error_message, 'Worker failure'), 2000),
        'SERVICE',
        p_worker_name
    );

    RETURN next_status;
END;
$$;

ALTER FUNCTION integration.claim_outbox_events(TEXT, INTEGER)
    OWNER TO agrisentry_admin;
ALTER FUNCTION integration.mark_outbox_published(UUID, TEXT)
    OWNER TO agrisentry_admin;
ALTER FUNCTION integration.mark_outbox_failed(UUID, TEXT, TEXT, INTEGER)
    OWNER TO agrisentry_admin;
ALTER FUNCTION integration.requeue_stale_outbox_claims(INTEGER)
    OWNER TO agrisentry_admin;
ALTER FUNCTION decision.requeue_stale_jobs(INTEGER)
    OWNER TO agrisentry_admin;
ALTER FUNCTION decision.claim_job(UUID, UUID, TEXT)
    OWNER TO agrisentry_admin;
ALTER FUNCTION decision.complete_job(UUID, UUID, TEXT, JSONB)
    OWNER TO agrisentry_admin;
ALTER FUNCTION decision.fail_job(UUID, UUID, TEXT, TEXT, TEXT, INTEGER)
    OWNER TO agrisentry_admin;

GRANT EXECUTE
    ON FUNCTION integration.claim_outbox_events(TEXT, INTEGER),
       integration.mark_outbox_published(UUID, TEXT),
       integration.mark_outbox_failed(UUID, TEXT, TEXT, INTEGER),
       integration.requeue_stale_outbox_claims(INTEGER),
       decision.requeue_stale_jobs(INTEGER),
       decision.claim_job(UUID, UUID, TEXT),
       decision.complete_job(UUID, UUID, TEXT, JSONB),
       decision.fail_job(UUID, UUID, TEXT, TEXT, TEXT, INTEGER)
    TO agrisentry_worker, agrisentry_admin;

INSERT INTO audit.schema_migrations (
    version,
    description
)
VALUES (
    '038_v2_worker_claim_and_outbox_functions',
    'Atomic outbox claim and durable Celery job lifecycle'
)
ON CONFLICT (version) DO NOTHING;

COMMIT;
