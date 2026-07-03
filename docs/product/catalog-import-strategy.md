# Estratégia de importação do catálogo

## Princípio central

O banco está preparado para muitas cultivares, empresas, traits, stacks e
alvos, mas dados de mercado e dados regulatórios não devem ser inventados.

A importação seguirá o fluxo:

```text
fonte oficial ou documento técnico
  → arquivo de staging
  → validação estrutural
  → resolução de identidades
  → revisão humana
  → catalog release
  → publicação
  → invalidação do cache Redis
```

## Templates incluídos

```text
imports/templates/biological_targets.csv
imports/templates/cultivars.csv
imports/templates/technology_stacks.csv
imports/templates/cultivar_stack_links.csv
imports/templates/stage_target_cards.csv
```

## Validações futuras do importador

- unicidade por código e identidade científica;
- empresa existente;
- cultura compatível;
- trait existente;
- stack composto por traits publicados;
- cultivar ligada somente a stacks verificados;
- fonte documental obrigatória;
- hash do conteúdo;
- relatório de conflitos;
- importação idempotente;
- publicação somente após revisão.

## Dados demonstrativos

O seed `040_v2_demo_operational_education.sql` usa nomes explicitamente
fictícios para empresa, cultivares, traits e stack.

Os alvos biológicos com nomes científicos reais são usados apenas para
demonstrar navegação e scouting. O seed não declara doses, registro de
produtos, eficácia regulatória, níveis de ação ou recomendações de campo.
