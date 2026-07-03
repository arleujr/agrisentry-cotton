# Escopo proposto — Parte 5C.2

## Portal administrativo

```text
/app/admin/sources
/app/admin/imports
/app/admin/targets
/app/admin/cultivars
/app/admin/technology-stacks
/app/admin/active-ingredients
/app/admin/rules
/app/admin/articles
/app/admin/releases
```

## Banco

```text
catalog.import_batches
catalog.import_files
catalog.import_rows
catalog.identity_matches
catalog.review_tasks
catalog.review_decisions
catalog.publication_requests
```

## Fluxo

```text
arquivo
→ staging
→ validação
→ normalização
→ deduplicação
→ revisão humana
→ catalog release
→ publicação
→ invalidação do cache
```

## Primeiro recorte real

Plantas daninhas prioritárias no algodão, com identidade, identificação,
monitoramento, controles integrados, fontes e regras químicas rastreáveis.
