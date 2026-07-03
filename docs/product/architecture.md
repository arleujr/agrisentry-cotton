# Arquitetura da Parte 5B

## Camadas

```mermaid
flowchart TD
    Views[Views Vue] --> Stores[Pinia stores]
    Views --> Components[Componentes de domínio]
    Stores --> API[API facade]
    API --> Mock[Mock API persistente]
    API --> Real[FastAPI V2]
    Real --> Auditor[Celery + PostgreSQL]
```

## Princípios

- Vue 3 com Composition API e TypeScript;
- rotas carregadas sob demanda;
- Pinia para sessão, catálogo e notificações;
- uma única fachada de API;
- mesmo contrato para mock e backend real;
- idempotência gerada nas operações críticas;
- polling isolado em composable;
- geometria editada como GeoJSON;
- sem regras agronômicas fixadas no frontend;
- decisões sempre explicadas por checks do backend.

## Estrutura

```text
src/
  assets/
  components/
    common/
    dashboard/
    fields/
    layout/
    phenology/
  composables/
  router/
  services/api/
  stores/
  types/
  utils/
  views/
    auditor/
    catalog/
    crop-cycles/
    education/
    fields/
    scouting/
    stewardship/
```

## Modo demonstração

O mock mantém seus dados no `localStorage`, permitindo criar talhões,
ciclos, scouting, planos e avaliações sem PostgreSQL ou Redis.

O mock não é um motor agronômico. Os resultados são marcados como
demonstrativos e existem apenas para apresentação da experiência.
