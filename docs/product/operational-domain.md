# Parte 5A — Domínio operacional

## Separação entre talhão e ciclo agrícola

O talhão passa a ser uma entidade permanente:

```text
Talhão
  ├── limite geográfico atual
  ├── ciclo 2026/27
  ├── ciclo 2027/28
  └── ciclo 2028/29
```

A data de emergência, cultivar, pacote biotecnológico e safra pertencem ao
ciclo agrícola, não ao cadastro permanente do talhão.

## Fluxo operacional

```mermaid
flowchart TD
    A[Cadastrar talhão] --> B[Desenhar ou importar polígono]
    B --> C[Criar ciclo agrícola]
    C --> D[Selecionar cultura]
    D --> E[Selecionar cultivar]
    E --> F[Selecionar technology stack]
    F --> G[Registrar scouting]
    G --> H[Submeter avaliação]
    H --> I[Registrar aplicação executada]
    F --> J[Planejar stewardship e refúgio]
```

## Entidades utilizadas

```text
mipd.fields
spatial.field_boundaries
tenant.field_crop_cycles
spatial.crop_cycle_planting_areas
tenant.scouting_sessions
tenant.scouting_observations
tenant.observation_measurements
tenant.field_stewardship_plans
spatial.refuge_areas
spatial.refuge_spatial_metrics
```

## Compatibilidade progressiva

O cadastro permanente continua na tabela `mipd.fields` para preservar a
compatibilidade com a V1. A migração 039 torna `emergence_at` opcional e
adiciona os campos de registro permanente.

A evolução futura poderá mover o cadastro para um schema exclusivamente
V2 sem alterar os contratos HTTP.
