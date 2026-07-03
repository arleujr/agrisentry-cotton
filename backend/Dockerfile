FROM python:3.12-slim-bookworm AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

RUN addgroup --system agrisentry \
    && adduser --system --ingroup agrisentry agrisentry

COPY pyproject.toml /app/pyproject.toml
COPY app /app/app

RUN pip install --upgrade pip \
    && pip install .

FROM base AS runtime

USER agrisentry
EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

FROM base AS test

USER root
COPY tests /app/tests
RUN pip install ".[dev]"

CMD ["pytest", "-q", "tests"]
