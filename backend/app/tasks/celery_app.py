from __future__ import annotations

from celery import Celery

from app.config import get_settings

settings = get_settings()

celery_app = Celery(
    "agrisentry_cotton",
    broker=settings.celery_broker_url,
    backend=settings.celery_result_backend,
    include=[
        "app.tasks.dispatcher",
        "app.tasks.evaluation",
    ],
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    task_acks_late=True,
    task_reject_on_worker_lost=True,
    task_track_started=True,
    worker_prefetch_multiplier=1,
    broker_connection_retry_on_startup=True,
    task_time_limit=settings.celery_task_time_limit_seconds,
    task_soft_time_limit=settings.celery_task_soft_time_limit_seconds,
    beat_schedule={
        "dispatch-agrisentry-outbox": {
            "task": "agrisentry.dispatch_outbox",
            "schedule": 2.0,
        },
        "recover-stale-agrisentry-work": {
            "task": "agrisentry.recover_stale_work",
            "schedule": 60.0,
        },
    },
    task_routes={
        "agrisentry.dispatch_outbox": {"queue": "dispatcher"},
        "agrisentry.recover_stale_work": {"queue": "dispatcher"},
        "agrisentry.evaluate_assessment": {"queue": "assessments"},
    },
)
