# Contrato HTTP inicial

## Autenticação

Ambiente local:

```text
AUTH_MODE=trusted_headers
X-Organization-ID
X-User-ID
```

Ambiente publicado:

```text
AUTH_MODE=jwt
Authorization: Bearer <token>
```

O endpoint de demonstração é:

```http
POST /v2/auth/guest
```

Os UUIDs do tenant e do usuário de demonstração são configuráveis. Eles
precisam existir no banco.

## Submeter avaliação

```http
POST /v2/crop-cycles/{crop_cycle_id}/application-assessments
Idempotency-Key: <chave única>
```

Resposta:

```http
202 Accepted
```

```json
{
  "assessment_id": "uuid",
  "job_id": "uuid",
  "status": "QUEUED",
  "status_url": "/v2/application-assessments/uuid/status",
  "replayed": false
}
```

O corpo pode conter:

- alvo biológico;
- observação de scouting;
- modalidade;
- horário planejado;
- snapshot climático;
- candidatos específicos;
- misturas específicas.

## Polling

```http
GET /v2/application-assessments/{id}/status
```

Estados:

```text
PENDING
QUEUED
RUNNING
COMPLETED
FAILED
CANCELED
EXPIRED
```

## Resultado completo

```http
GET /v2/application-assessments/{id}
```

Retorna candidatos, decisões e checks explicáveis.

## Histórico de aplicação

```http
POST /v2/crop-cycles/{id}/applications
GET  /v2/crop-cycles/{id}/applications
```

A criação também exige `Idempotency-Key`.

## Catálogo com Redis

```http
GET /v2/catalog/active-ingredients
```

O cache atual usa TTL de cinco minutos. A invalidação por publicação de
release será conectada ao pipeline de importação em uma parte posterior.
