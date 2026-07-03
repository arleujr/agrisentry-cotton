# Índice dos ADRs

| ID | Título | Status |
|---|---|---|
| 0001 | Monólito modular com workers separados | Aceito |
| 0002 | PostgreSQL + PostGIS como motor geoespacial | Aceito |
| 0003 | Auditor assíncrono com Celery, Redis e Transactional Outbox | Aceito |
| 0004 | Redis como cache versionado | Aceito |
| 0005 | Multi-tenancy com JWT, RLS e chaves compostas | Aceito |
| 0006 | Motor determinístico, restritivo e fail-closed | Aceito |
| 0007 | Versionamento imutável e snapshots | Aceito |
| 0008 | Compatibilidade progressiva V1/V2 | Aceito |
| 0009 | Infraestrutura local e cloud | Aceito |
| 0010 | Guest Login em tenant demo | Aceito |
| 0011 | Catálogo público e operações privadas | Aceito |
| 0012 | Idempotência e observabilidade | Aceito |

## Política de evolução

- Um ADR aceito não é reescrito para esconder uma mudança.
- Mudanças relevantes geram novo ADR que substitui o anterior.
- Estados permitidos: Proposto, Aceito, Rejeitado, Substituído e Depreciado.
- Implementações devem referenciar o ADR correspondente em PRs e migrações.
