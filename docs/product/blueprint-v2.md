# AgriSentry - Cotton
## Blueprint de Domínio V2

**Status:** baseline arquitetural aprovado  
**Objetivo:** transformar o protótipo V1 em uma plataforma SaaS AgTech multi-tenant para proteção fitossanitária, stewardship, genética, manejo do algodoeiro e auditoria técnica automatizada.

---

## 1. Decisões arquiteturais principais

1. **Arquitetura inicial:** monólito modular em FastAPI, com workers Celery separados. O domínio será dividido em módulos claros, sem adotar microserviços prematuramente.
2. **Banco transacional e geoespacial:** PostgreSQL + PostGIS. O PostgreSQL executará área, distância, interseção, contenção e conformidade espacial.
3. **Processamento assíncrono:** Celery + Redis. Avaliações complexas serão submetidas como jobs e persistidas no PostgreSQL.
4. **Cache:** Redis com chaves versionadas para catálogos publicados. Redis não será a fonte de verdade de auditoria.
5. **Multi-tenancy:** `organization_id` será obrigatório em todo dado privado. O isolamento será reforçado por PostgreSQL Row-Level Security, filtros no ORM e chaves estrangeiras compostas.
6. **Motor de decisão:** interseção determinística de regras. Nenhuma regra de trait poderá ampliar uma permissão regulatória.
7. **Versionamento:** regras, catálogos, fontes e decisões terão versão, vigência e status editorial.
8. **Explicabilidade:** toda decisão armazenará checks, evidências, versões das regras e snapshot dos dados usados.
9. **Compatibilidade:** `/v1` continuará funcionando durante a transição; a nova arquitetura será exposta sob `/v2`.
10. **Nome do produto:** **AgriSentry - Cotton**.

---

## 2. Visão dos bounded contexts

```mermaid
flowchart LR
    IAM[Identity & Tenancy]
    CATALOG[Catálogo Técnico]
    GEN[Genética & Biotecnologia]
    CROP[Ciclos Agrícolas]
    PHYTO[Alvos Fitossanitários]
    SCOUT[Monitoramento & Limiares]
    CTRL[Métodos de Controle]
    REG[Regulatório & Bula]
    STEW[Stewardship & Refúgio]
    SPATIAL[Geoespacial]
    WEATHER[Clima]
    OPS[Operações & Histórico]
    DECISION[Auditor Técnico]
    KNOW[Hub Educacional]
    INTEGRATION[Importações & Fontes]

    IAM --> CROP
    CATALOG --> GEN
    CATALOG --> PHYTO
    GEN --> CROP
    CROP --> SCOUT
    PHYTO --> SCOUT
    CTRL --> DECISION
    REG --> DECISION
    GEN --> DECISION
    SCOUT --> DECISION
    STEW --> DECISION
    SPATIAL --> STEW
    WEATHER --> DECISION
    OPS --> DECISION
    DECISION --> KNOW
    INTEGRATION --> CATALOG
    INTEGRATION --> REG
    INTEGRATION --> GEN
```

---

## 3. Organização dos schemas PostgreSQL

| Schema | Responsabilidade | Tipo de dado |
|---|---|---|
| `iam` | usuários, organizações, membros, papéis | privado |
| `catalog` | culturas, cultivares, empresas, traits, eventos, ingredientes | público/versionado |
| `agronomy` | alvos, estágios, limiares, controles e regras técnicas | público/versionado |
| `tenant` | propriedades, talhões, ciclos, scouting, aplicações | privado/multi-tenant |
| `spatial` | limites, áreas plantadas, refúgios e zonas de manejo | privado/multi-tenant |
| `decision` | avaliações, candidatos, checks, jobs e snapshots | privado/multi-tenant |
| `knowledge` | artigos, mídias e cartilhas visuais | público/versionado |
| `integration` | fontes, lotes de importação e staging | administrativo |
| `audit` | trilha de auditoria e eventos de segurança | privado/imutável |

`organization_id` será a chave do tenant. Tabelas públicas de catálogo não terão `organization_id`.

---

## 4. Diagrama lógico de entidades

### 4.1 Identidade, propriedade e ciclo agrícola

```mermaid
erDiagram
    ORGANIZATIONS ||--o{ ORGANIZATION_MEMBERS : possui
    USERS ||--o{ ORGANIZATION_MEMBERS : participa
    ORGANIZATIONS ||--o{ FARMS : possui
    FARMS ||--o{ FIELDS : possui
    FIELDS ||--o{ FIELD_BOUNDARIES : delimita
    FIELDS ||--o{ FIELD_CROP_CYCLES : recebe
    CROPS ||--o{ FIELD_CROP_CYCLES : cultura
    CULTIVARS ||--o{ FIELD_CROP_CYCLES : cultivar
    TECHNOLOGY_STACKS ||--o{ FIELD_CROP_CYCLES : stack
    FIELD_CROP_CYCLES ||--o{ CROP_CYCLE_PLANTING_AREAS : area
    FIELD_CROP_CYCLES ||--o{ SCOUTING_SESSIONS : monitoramento
    FIELD_CROP_CYCLES ||--o{ APPLICATION_EVENTS : operacoes
    FIELD_CROP_CYCLES ||--o{ FIELD_STEWARDSHIP_PLANS : exige
    FIELD_CROP_CYCLES ||--o{ APPLICATION_ASSESSMENTS : avalia
```

### 4.2 Catálogo genético e biotecnológico

```mermaid
erDiagram
    SEED_COMPANIES ||--o{ CULTIVAR_COMPANY_ROLES : participa
    CULTIVARS ||--o{ CULTIVAR_COMPANY_ROLES : possui
    CULTIVARS ||--o{ CULTIVAR_REGISTRATIONS : registro
    CULTIVARS ||--o{ CULTIVAR_AGRONOMIC_PROFILES : perfil
    CULTIVARS ||--o{ CULTIVAR_MARKET_OFFERINGS : oferta
    CULTIVARS ||--o{ CULTIVAR_TECHNOLOGY_STACKS : expressa
    TECHNOLOGY_STACKS ||--o{ CULTIVAR_TECHNOLOGY_STACKS : compoe
    TECHNOLOGY_STACKS ||--o{ TECHNOLOGY_STACK_EVENTS : contem
    BIOTECH_EVENTS ||--o{ TECHNOLOGY_STACK_EVENTS : integra
    BIOTECH_EVENTS ||--o{ EVENT_GENES : possui
    BIOTECH_GENES ||--o{ EVENT_GENES : gene
    BIOTECH_EVENTS ||--o{ EVENT_PROTEINS : expressa
    BIOTECH_PROTEINS ||--o{ EVENT_PROTEINS : proteina
    TECHNOLOGY_STACKS ||--o{ STACK_APPLICATION_RULES : restringe
    TECHNOLOGY_STACKS ||--o{ STACK_TARGET_PROTECTION_PROFILES : protege
    TECHNOLOGY_STACKS ||--o{ STACK_STEWARDSHIP_PROGRAMS : exige
    ACTIVE_INGREDIENTS ||--o{ TRAIT_ACTIVE_INGREDIENT_COMPATIBILITY : ingrediente
    BIOTECH_TRAITS ||--o{ TRAIT_ACTIVE_INGREDIENT_COMPATIBILITY : trait
```

### 4.3 Alvos, monitoramento e limiares

```mermaid
erDiagram
    BIOLOGICAL_TARGET_CATEGORIES ||--o{ BIOLOGICAL_TARGETS : classifica
    BIOLOGICAL_TARGETS ||--o{ TARGET_CROP_RELATIONS : afeta
    CROPS ||--o{ TARGET_CROP_RELATIONS : hospedeira
    BIOLOGICAL_TARGETS ||--o{ TARGET_STAGE_WINDOWS : ocorre
    CROP_STAGES ||--o{ TARGET_STAGE_WINDOWS : janela
    BIOLOGICAL_TARGETS ||--o{ TARGET_IMAGES : ilustra
    BIOLOGICAL_TARGETS ||--o{ THRESHOLD_RULES : possui
    SAMPLING_METHODS ||--o{ THRESHOLD_RULES : mede
    MONITORING_METRICS ||--o{ THRESHOLD_RULES : metrica
    SCOUTING_SESSIONS ||--o{ SCOUTING_OBSERVATIONS : contem
    BIOLOGICAL_TARGETS ||--o{ SCOUTING_OBSERVATIONS : alvo
    SCOUTING_OBSERVATIONS ||--o{ OBSERVATION_MEASUREMENTS : mede
    MONITORING_METRICS ||--o{ OBSERVATION_MEASUREMENTS : metrica
```

### 4.4 Controle, regulatório e misturas

```mermaid
erDiagram
    CONTROL_METHODS ||--o{ CONTROL_ACTIONS : agrupa
    BIOLOGICAL_TARGETS ||--o{ TARGET_CONTROL_RULES : alvo
    CONTROL_ACTIONS ||--o{ TARGET_CONTROL_RULES : acao
    ACTIVE_INGREDIENTS ||--o{ PRODUCT_ACTIVE_INGREDIENTS : compoe
    REGISTERED_PRODUCTS ||--o{ PRODUCT_ACTIVE_INGREDIENTS : produto
    REGISTERED_PRODUCTS ||--o{ PRODUCT_REGISTRATIONS : registro
    PRODUCT_REGISTRATIONS ||--o{ LABEL_VERSIONS : versao
    LABEL_VERSIONS ||--o{ REGISTERED_USE_PATTERNS : autoriza
    ACTIVE_INGREDIENTS ||--o{ STACK_APPLICATION_RULES : ingrediente
    MIXTURE_RULES ||--o{ MIXTURE_RULE_COMPONENTS : contem
    ACTIVE_INGREDIENTS ||--o{ MIXTURE_RULE_COMPONENTS : componente
    BIOLOGICAL_CONTROL_AGENTS ||--o{ MIXTURE_RULE_COMPONENTS : componente
    ADJUVANTS ||--o{ MIXTURE_RULE_COMPONENTS : componente
```

### 4.5 Stewardship e espacial

```mermaid
erDiagram
    STEWARDSHIP_PROGRAMS ||--o{ STEWARDSHIP_RULES : contem
    STEWARDSHIP_RULES ||--o{ STEWARDSHIP_RULE_PARAMETERS : parametriza
    TECHNOLOGY_STACKS ||--o{ STACK_STEWARDSHIP_PROGRAMS : exige
    STEWARDSHIP_PROGRAMS ||--o{ STACK_STEWARDSHIP_PROGRAMS : aplica
    FIELD_CROP_CYCLES ||--o{ FIELD_STEWARDSHIP_PLANS : plano
    FIELD_STEWARDSHIP_PLANS ||--o{ REFUGE_AREAS : possui
    FIELD_STEWARDSHIP_PLANS ||--o{ STEWARDSHIP_EVIDENCE : comprova
    FIELD_STEWARDSHIP_PLANS ||--o{ STEWARDSHIP_VALIDATIONS : valida
    FIELDS ||--o{ FIELD_BOUNDARIES : limite
    FIELD_CROP_CYCLES ||--o{ CROP_CYCLE_PLANTING_AREAS : area
    REFUGE_AREAS ||--o{ REFUGE_SPATIAL_METRICS : calcula
```

### 4.6 Auditor, jobs e evidências

```mermaid
erDiagram
    APPLICATION_ASSESSMENTS ||--o{ ASSESSMENT_CANDIDATES : avalia
    ASSESSMENT_CANDIDATES ||--o{ ASSESSMENT_CHECK_RESULTS : verifica
    ASSESSMENT_CHECK_RESULTS ||--o{ ASSESSMENT_EVIDENCE : fundamenta
    APPLICATION_ASSESSMENTS ||--|| ASSESSMENT_INPUT_SNAPSHOTS : congela
    APPLICATION_ASSESSMENTS ||--o{ ASSESSMENT_RULE_SNAPSHOTS : registra
    APPLICATION_ASSESSMENTS ||--|| ASSESSMENT_JOBS : processa
    ASSESSMENT_JOBS ||--o{ JOB_ATTEMPTS : tenta
    APPLICATION_ASSESSMENTS ||--o{ OUTBOX_EVENTS : publica
```

---

## 5. Processamento geoespacial

### 5.1 Armazenamento

- Geometrias persistidas em `geometry(MultiPolygon, 4326)`.
- Índices GiST em todas as geometrias consultadas.
- O backend enviará GeoJSON apenas para cadastro, edição e visualização necessária.
- Geometrias brutas não serão transportadas em cada avaliação.

### 5.2 Cálculos no PostgreSQL

Área real em hectares:

```sql
ST_Area(geom::geography) / 10000.0
```

Distância geodésica:

```sql
ST_DistanceSpheroid(
  ST_Centroid(a.geom),
  ST_Centroid(b.geom),
  'SPHEROID["WGS 84",6378137,298.257223563]'
)
```

Proximidade:

```sql
ST_DWithin(a.geom::geography, b.geom::geography, :distance_meters)
```

Interseção:

```sql
ST_Intersects(a.geom, b.geom)
```

### 5.3 Funções de domínio no banco

- `spatial.calculate_area_hectares`
- `spatial.calculate_refuge_percentage`
- `spatial.calculate_minimum_distance`
- `spatial.validate_refuge_intersection`
- `spatial.validate_refuge_configuration`
- `spatial.evaluate_refuge_geometry`

O FastAPI orquestra chamadas e transforma resultados em checks; não executa matemática espacial pesada em Python.

### 5.4 Métricas derivadas

Resultados frequentes serão persistidos em `refuge_spatial_metrics`:

- área calculada;
- percentual;
- distância mínima;
- sobreposição;
- data do cálculo;
- hash das geometrias;
- versão da função.

Uma nova geometria invalida as métricas anteriores.

---

## 6. Motor de auditoria assíncrono

```mermaid
sequenceDiagram
    participant UI as Vue
    participant API as FastAPI
    participant DB as PostgreSQL
    participant OUT as Outbox Dispatcher
    participant REDIS as Redis
    participant WORKER as Celery Worker

    UI->>API: POST application-assessments
    API->>DB: cria assessment PENDING + outbox event
    DB-->>API: commit
    API-->>UI: 202 Accepted + assessment_id + status_url
    OUT->>DB: lê eventos não publicados
    OUT->>REDIS: envia task
    WORKER->>REDIS: recebe task
    WORKER->>DB: status RUNNING
    WORKER->>DB: executa checks e snapshots
    WORKER->>DB: status COMPLETED/FAILED
    UI->>API: GET assessment status
    API->>DB: lê resultado
    API-->>UI: status e decisão detalhada
```

### 6.1 Estados do job

```text
PENDING
QUEUED
RUNNING
RETRYING
COMPLETED
FAILED
CANCELED
EXPIRED
```

### 6.2 Garantias

- `Idempotency-Key` obrigatório na submissão;
- criação da avaliação e do evento outbox na mesma transação;
- retry exponencial para falhas transitórias;
- timeout interno por etapa;
- resultado durável no PostgreSQL;
- tasks idempotentes;
- `correlation_id`, `organization_id` e `assessment_id` em cada execução.

### 6.3 Acompanhamento pelo frontend

MVP:

```text
POST → 202
GET /status a cada 1–2 segundos
```

Evolução:

- Server-Sent Events para atualização unidirecional;
- WebSocket apenas se houver necessidade bidirecional contínua.

---

## 7. Pipeline de checks do Auditor Técnico

1. contexto do tenant;
2. completude de dados;
3. validade do ciclo agrícola;
4. identidade da cultivar e stack;
5. eficácia sobre o alvo;
6. nível de ação;
7. registro regulatório;
8. janela de cultura, estágio e DAE;
9. compatibilidade genética;
10. modalidade e cut-off do stack;
11. mistura e antagonismos;
12. clima e janela de aplicação;
13. histórico, rotação e carryover;
14. stewardship e refúgio;
15. resistência e proteção Bt;
16. alternativas de manejo integrado.

Cada check implementará uma interface comum e produzirá resultado explicável.

---

## 8. Matriz de precedência

### 8.1 Severidade

| Severidade | Efeito |
|---|---|
| `HARD_BLOCK` | impede a ação |
| `CONDITIONAL` | permite apenas com condições explícitas |
| `WARNING` | não impede, mas exige ciência |
| `INFO` | orientação educativa |

### 8.2 Autoridade

| Autoridade | Peso padrão |
|---|---|
| `REGULATORY` | máximo |
| `LABEL` | máximo |
| `BIOSAFETY_APPROVAL` | máximo |
| `REGISTRANT_STEWARDSHIP` | alto |
| `INDUSTRY_PROGRAM` | alto |
| `TECHNICAL_GUIDELINE` | médio |
| `RESEARCH_RECOMMENDATION` | médio |
| `INTERNAL_POLICY` | configurável |

### 8.3 Precedência entre efeitos

```text
PROHIBIT
> RESTRICT
> ALLOW_WITH_CONDITIONS
> ALLOW
```

`UNKNOWN` nunca é convertido em `ALLOW`.

### 8.4 Matriz operacional

| Camada | Falha | Resultado padrão |
|---|---|---|
| tenant ou autorização | acesso cruzado | rejeição HTTP |
| dados críticos ausentes | cultivar/stack não confirmado | `INSUFFICIENT_DATA` |
| bula/registro | uso não autorizado | `BLOCKED` |
| cultura/estágio/DAE | fora da janela | `BLOCKED` |
| trait HT | incompatível ou desconhecido para over-the-top | `BLOCKED` ou `INSUFFICIENT_DATA` |
| modalidade do stack | modalidade proibida | `BLOCKED` |
| mistura | incompatibilidade severa | `BLOCKED` |
| nível de ação | não atingido | candidato químico não elegível; monitoramento sugerido |
| clima | condição insegura | `BLOCKED` para o horário planejado |
| carryover | intervalo não cumprido | `BLOCKED` |
| stewardship regulatório | não conformidade | `BLOCKED` |
| stewardship técnico | não conformidade | `WARNING` ou `CONDITIONAL` |
| proteção Bt | alvo coberto e abaixo do limiar | monitoramento |
| eficácia insuficiente | baixa ou desconhecida | não recomendar |

### 8.5 Resultado final

```text
ELIGIBLE
ELIGIBLE_WITH_CONDITIONS
WARNING
BLOCKED
INSUFFICIENT_DATA
```

Algoritmo:

```text
se houver HARD_BLOCK falho:
    BLOCKED
senão se houver dado crítico UNKNOWN:
    INSUFFICIENT_DATA
senão se houver condições obrigatórias:
    ELIGIBLE_WITH_CONDITIONS
senão se houver warnings:
    WARNING
senão:
    ELIGIBLE
```

---

## 9. Cache Redis

### 9.1 Escopo

Cachear:

- cultivares;
- technology stacks;
- alvos;
- janelas fenológicas;
- artigos;
- catálogos publicados;
- regras públicas consolidadas.

Não usar Redis como fonte de verdade para avaliações, resultados, auditoria, scouting, operações ou stewardship.

### 9.2 Chaves versionadas

```text
catalog:published-version
catalog:{version}:cultivars:{filters_hash}
catalog:{version}:technology-stacks:{stack_id}
catalog:{version}:targets:{target_id}
knowledge:{version}:timeline:{crop_code}
```

Publicação de batch:

1. criar versão nova;
2. aquecer chaves críticas;
3. trocar `catalog:published-version`;
4. manter a versão anterior por período curto;
5. expirar chaves antigas.

### 9.3 Proteções

- TTL com jitter;
- lock contra cache stampede;
- compressão para payloads grandes;
- tenant no prefixo de caches privados;
- broker, cache e pub/sub com namespaces separados.

---

## 10. Multi-tenancy e segurança

### 10.1 Defesa em profundidade

1. JWT/OIDC contém `user_id`, `organization_id` e papéis;
2. middleware resolve o tenant;
3. repositories filtram por `organization_id`;
4. PostgreSQL RLS protege tabelas privadas;
5. workers Celery também configuram o contexto do tenant;
6. auditoria registra acesso e mutações.

### 10.2 Row-Level Security

Em cada transação:

```sql
SELECT set_config('app.organization_id', :organization_id, true);
SELECT set_config('app.user_id', :user_id, true);
```

Policy conceitual:

```sql
USING (
  organization_id = current_setting('app.organization_id', true)::uuid
)
```

### 10.3 Integridade entre tenants

Tabelas privadas usarão `UNIQUE (organization_id, id)` e chaves estrangeiras privadas incluirão `organization_id`.

### 10.4 Guest Login

- tenant exclusivo de demonstração;
- JWT de curta duração;
- permissões limitadas;
- escrita bloqueada ou restaurada periodicamente;
- dados ricos e fictícios;
- rate limit;
- reset automático por job agendado.

---

## 11. Arquitetura de serviços

```mermaid
flowchart TB
    USER[Usuário]
    VUE[Vue 3 / Vercel]
    API[FastAPI API]
    AUTH[Auth / JWT]
    PG[(PostgreSQL + PostGIS)]
    REDIS[(Redis)]
    WORKER[Celery Worker]
    BEAT[Celery Beat]
    STORAGE[(Object Storage)]
    IMPORT[Import Workers]
    OBS[Logs, Metrics, Traces]

    USER --> VUE
    VUE --> AUTH
    VUE --> API
    API --> PG
    API --> REDIS
    API --> STORAGE
    API --> OBS
    WORKER --> REDIS
    WORKER --> PG
    WORKER --> STORAGE
    WORKER --> OBS
    BEAT --> REDIS
    IMPORT --> PG
    IMPORT --> STORAGE
    IMPORT --> REDIS
```

### 11.1 Processos executáveis

- `api`: FastAPI;
- `worker-assessment`: auditorias;
- `worker-import`: importação e normalização;
- `worker-spatial`: validações geoespaciais em lote;
- `beat`: agendas, expiração, reset demo e aquecimento de cache;
- `frontend`: Vue;
- `migrate`: migrações;
- `seed`: catálogo e demo.

Todos podem compartilhar o mesmo código-base e imagens Docker, mudando apenas o comando.

---

## 12. Estrutura de código recomendada

```text
backend/
├── src/agrisentry/
│   ├── api/
│   │   ├── v1/
│   │   └── v2/
│   ├── modules/
│   │   ├── iam/
│   │   ├── catalog/
│   │   ├── genetics/
│   │   ├── crop_cycles/
│   │   ├── phytosanitary/
│   │   ├── scouting/
│   │   ├── control/
│   │   ├── regulatory/
│   │   ├── stewardship/
│   │   ├── spatial/
│   │   ├── weather/
│   │   ├── operations/
│   │   ├── decision/
│   │   ├── knowledge/
│   │   └── integrations/
│   ├── infrastructure/
│   │   ├── database/
│   │   ├── cache/
│   │   ├── queue/
│   │   ├── storage/
│   │   └── observability/
│   ├── workers/
│   └── main.py
├── migrations/
├── seeds/
├── tests/
└── docker/
```

Cada módulo terá `domain/`, `application/`, `infrastructure/` e `api/`.

---

## 13. Endpoints V2 principais

### Autenticação e demo

```http
POST /v2/auth/guest
GET  /v2/me
GET  /v2/organizations/current
```

### Catálogo

```http
GET /v2/catalog/cultivars
GET /v2/catalog/cultivars/{cultivar_id}
GET /v2/catalog/technology-stacks/{stack_id}
GET /v2/catalog/targets
GET /v2/catalog/targets/{target_id}
GET /v2/catalog/crops/{crop_id}/timeline
```

### Propriedades e ciclos

```http
POST /v2/farms
POST /v2/fields
PUT  /v2/fields/{field_id}/boundary
POST /v2/fields/{field_id}/crop-cycles
GET  /v2/crop-cycles/{crop_cycle_id}
PUT  /v2/crop-cycles/{crop_cycle_id}/cultivar
PUT  /v2/crop-cycles/{crop_cycle_id}/planting-area
```

### Scouting

```http
POST /v2/crop-cycles/{crop_cycle_id}/scouting-sessions
POST /v2/scouting-sessions/{session_id}/observations
GET  /v2/crop-cycles/{crop_cycle_id}/active-targets
```

### Stewardship

```http
POST /v2/crop-cycles/{crop_cycle_id}/stewardship-plans
GET  /v2/crop-cycles/{crop_cycle_id}/stewardship-status
POST /v2/stewardship-plans/{plan_id}/refuge-areas
PUT  /v2/refuge-areas/{refuge_area_id}/geometry
POST /v2/stewardship-plans/{plan_id}/validate
```

### Auditor

```http
POST /v2/crop-cycles/{crop_cycle_id}/application-assessments
GET  /v2/application-assessments/{assessment_id}
GET  /v2/application-assessments/{assessment_id}/status
POST /v2/application-assessments/{assessment_id}/cancel
```

### Hub educacional

```http
GET /v2/knowledge/timeline
GET /v2/knowledge/articles
GET /v2/knowledge/articles/{article_id}
```

---

## 14. Infraestrutura local

Serviços do `docker-compose.yml`:

```text
frontend
api
worker
beat
postgres-postgis
redis
minio
migrate
seed
```

Opcionalmente: `mailhog` e `pgadmin`.

Comando esperado:

```bash
docker compose up --build
```

Inicialização:

1. healthcheck do PostgreSQL;
2. aplicação de migrações;
3. criação dos schemas;
4. seed de catálogo técnico de demonstração;
5. seed do tenant guest;
6. subida da API e workers;
7. subida do frontend.

Seeds idempotentes:

```text
001_reference_catalog
002_demo_tenant
003_demo_spatial
004_demo_assessments
```

---

## 15. Deploy cloud

Distribuição proposta:

- Frontend: Vercel;
- API: Render ou Railway;
- Celery Worker: serviço persistente no mesmo PaaS;
- Celery Beat: serviço separado;
- PostgreSQL/PostGIS: Supabase;
- Redis: serviço gerenciado;
- Object Storage: Supabase Storage ou S3 compatível.

Celery não será executado como função serverless efêmera.

Pipeline:

1. testes;
2. lint e typecheck;
3. build de imagens;
4. migração em release job;
5. deploy da API;
6. deploy dos workers;
7. smoke tests;
8. publicação do frontend.

---

## 16. Observabilidade

Obrigatório desde a V2:

- logs estruturados em JSON;
- `request_id`, `correlation_id`, `organization_id`, `job_id`;
- duração por check;
- taxa de jobs falhos;
- filas pendentes;
- cache hit ratio;
- queries lentas;
- eventos de RLS;
- traces entre API, worker e banco;
- alertas para importações incompletas.

---

## 17. Plano de migração progressiva

### Fase 0 — Congelamento e inventário

- backup do banco V1;
- catálogo das tabelas e endpoints atuais;
- testes de regressão;
- documentação dos seeds existentes.

### Fase 1 — Fundação de infraestrutura

- adicionar PostGIS;
- adicionar Redis;
- adicionar Celery;
- criar outbox;
- criar schemas V2;
- ativar observabilidade;
- manter V1 intacta.

### Fase 2 — IAM e multi-tenancy reforçado

- aplicar `organization_id` em todas as tabelas privadas;
- criar chaves compostas;
- ativar RLS;
- adaptar API V1 para contexto de tenant;
- testes de isolamento.

### Fase 3 — Catálogo V2

- criar culturas, cultivares, empresas, events, traits e stacks;
- criar fontes, batches e revisão;
- publicar primeira versão do catálogo;
- habilitar cache versionado.

### Fase 4 — Generalização fitossanitária

- criar `biological_targets`;
- migrar `weed_species` para categoria `WEED`;
- criar view de compatibilidade V1;
- introduzir janelas fenológicas e cartilha visual.

### Fase 5 — Ciclo agrícola e genética

- criar `field_crop_cycles`;
- associar cultivar e stack ao ciclo;
- migrar emergência e cultura de `fields`;
- manter adapter para V1.

### Fase 6 — Scouting universal

- criar sessões, observações e medições;
- migrar scouting V1;
- implementar limiares versionados;
- manter leitura V1 por view.

### Fase 7 — Motor assíncrono

- criar avaliações, jobs, checks e snapshots;
- publicar endpoints `/v2/application-assessments`;
- implementar polling;
- validar idempotência e retries.

### Fase 8 — Stewardship e espacial

- limites de talhão;
- áreas plantadas;
- planos;
- refúgios;
- funções PostGIS;
- validação de conformidade.

### Fase 9 — Frontend V2

- home com propriedades, talhões e alertas;
- cadastro guiado de ciclo/cultivar;
- guia fenológico interativo;
- modo manejo integrado;
- painel de jobs;
- Guest Login.

### Fase 10 — Depreciação V1

- medir uso;
- emitir avisos de depreciação;
- congelar escrita V1;
- manter leitura temporária;
- remover apenas após migração comprovada.

---

## 18. Estratégia de rollback

Cada fase terá:

- migração `up`;
- migração `down` quando segura;
- feature flag;
- dual-read ou dual-write temporário;
- reconciliação de dados;
- métricas de erro;
- plano de retorno.

Mudanças destrutivas ficam proibidas até o encerramento da compatibilidade.

---

## 19. Critérios de aceite

1. um tenant não consegue acessar dados de outro;
2. a API cria avaliação com `202 Accepted`;
3. o worker gera resultado durável e explicável;
4. uma falha entre commit e fila não perde o job;
5. o catálogo é publicado em nova versão sem downtime;
6. o cache muda de versão sem limpeza global;
7. um polígono de refúgio é validado no PostGIS;
8. o motor bloqueia modalidade incompatível com o trait;
9. o motor diferencia obrigação regulatória de orientação técnica;
10. a V1 continua funcionando durante a migração;
11. o ambiente local sobe com um único comando;
12. o Guest Login abre um tenant demo isolado.

---

## 20. Próximos artefatos

1. ADRs das decisões críticas;
2. DDL/migração PostgreSQL + PostGIS da fundação V2;
3. contratos OpenAPI dos endpoints V2;
4. interfaces do motor de checks;
5. `docker-compose.yml` completo;
6. seeds de catálogo e tenant demo;
7. wireframes da nova experiência;
8. implementação incremental por fases.
