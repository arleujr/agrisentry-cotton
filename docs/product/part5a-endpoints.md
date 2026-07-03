# Endpoints operacionais da Parte 5A

## Talhões

```http
POST  /v2/fields
GET   /v2/fields
GET   /v2/fields/{field_id}
PATCH /v2/fields/{field_id}
PUT   /v2/fields/{field_id}/boundary
```

## Ciclos agrícolas

```http
POST  /v2/crop-cycles
GET   /v2/crop-cycles
GET   /v2/crop-cycles/{cycle_id}
PATCH /v2/crop-cycles/{cycle_id}
```

## Scouting

```http
POST /v2/crop-cycles/{crop_cycle_id}/scouting-sessions
GET  /v2/crop-cycles/{crop_cycle_id}/scouting-sessions
POST /v2/scouting-sessions/{scouting_session_id}/observations
GET  /v2/scouting-sessions/{scouting_session_id}/observations
```

## Stewardship

```http
GET  /v2/catalog/technology-stacks/{technology_stack_id}/stewardship-programs
POST /v2/crop-cycles/{crop_cycle_id}/stewardship-plans
GET  /v2/crop-cycles/{crop_cycle_id}/stewardship-plans
POST /v2/stewardship-plans/{stewardship_plan_id}/refuge-areas
POST /v2/stewardship-plans/{stewardship_plan_id}/refresh-metrics
```

## Catálogo

```http
GET /v2/catalog/crops
GET /v2/catalog/companies
GET /v2/catalog/cultivars
GET /v2/catalog/technology-stacks
GET /v2/catalog/biological-targets
GET /v2/catalog/crop-stages
GET /v2/catalog/sampling-methods
GET /v2/catalog/monitoring-metrics
GET /v2/catalog/active-ingredients
```

## Educação

```http
GET /v2/education/stage-guide
GET /v2/education/targets/{target_id}
GET /v2/education/articles/{slug}
```

Rotas de criação usam `Idempotency-Key` quando a operação pode ser
repetida por falha de rede ou duplo clique.
