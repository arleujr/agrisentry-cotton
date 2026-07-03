# AgriSentry - Cotton
## Blueprint V2 — Parte 1: Architecture Decision Records

**Produto:** AgriSentry - Cotton  
**Entrega:** Parte 1 de 5  
**Status:** baseline técnico consolidado  
**Objetivo:** registrar as decisões arquiteturais que governarão o desenvolvimento do domínio V2.

## Por que ADRs

O projeto possui decisões críticas de segurança agronômica, multi-tenancy, geoprocessamento,
processamento assíncrono, versionamento e implantação. Essas decisões não podem permanecer
apenas em conversas ou comentários de código.

Cada ADR documenta:

- contexto;
- decisão;
- regras obrigatórias;
- consequências;
- alternativas rejeitadas;
- critérios de aceitação;
- impactos no banco, backend, frontend e infraestrutura.

## ADRs desta entrega

| ADR | Decisão |
|---|---|
| ADR-0001 | Monólito modular com workers separados |
| ADR-0002 | PostgreSQL + PostGIS como motor geoespacial |
| ADR-0003 | Auditor assíncrono com Celery, Redis e Transactional Outbox |
| ADR-0004 | Redis como cache versionado, nunca como fonte de verdade |
| ADR-0005 | Multi-tenancy com JWT, RLS e chaves compostas |
| ADR-0006 | Motor determinístico, restritivo e fail-closed |
| ADR-0007 | Versionamento imutável e snapshots de auditoria |
| ADR-0008 | Compatibilidade progressiva entre API V1 e V2 |
| ADR-0009 | Infraestrutura reproduzível local e portável para cloud |
| ADR-0010 | Guest Login em tenant demo isolado |
| ADR-0011 | Separação entre catálogo público e dados operacionais privados |
| ADR-0012 | Idempotência, correlação e observabilidade dos jobs |

## Ordem de leitura

1. ADR-0001
2. ADR-0005
3. ADR-0006
4. ADR-0007
5. ADR-0002
6. ADR-0003
7. ADR-0004
8. ADR-0008
9. ADR-0009
10. ADR-0010
11. ADR-0011
12. ADR-0012

## Entregas seguintes

### Parte 2 — Fundação do banco V2

- extensões PostgreSQL;
- PostGIS;
- schemas;
- tipos compartilhados;
- tenant context;
- RLS;
- outbox;
- jobs;
- fontes técnicas;
- versionamento;
- compatibilidade com V1.

### Parte 3 — Catálogo genético e fitossanitário

- empresas;
- cultivares;
- traits;
- eventos;
- genes;
- proteínas;
- technology stacks;
- alvos biológicos;
- janelas fenológicas;
- controles;
- fontes e revisões.

### Parte 4 — Auditor e stewardship

- avaliações assíncronas;
- checks;
- precedência;
- misturas;
- refúgio;
- funções PostGIS;
- snapshots;
- contratos OpenAPI.

### Parte 5 — Aplicação integrada e DX

- Docker Compose completo;
- Redis;
- Celery worker e beat;
- seed demo;
- Guest Login;
- frontend inicial V2;
- testes de integração;
- documentação de execução.
