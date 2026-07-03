# Rotas da interface

| Rota | Função |
|---|---|
| `/login` | Entrada e modo demonstração |
| `/app` | Dashboard operacional |
| `/app/fields` | Lista de talhões |
| `/app/fields/new` | Cadastro e desenho do talhão |
| `/app/fields/:fieldId` | Detalhe do talhão |
| `/app/crop-cycles` | Lista de ciclos |
| `/app/crop-cycles/new` | Cadastro guiado de ciclo |
| `/app/crop-cycles/:cycleId` | Detalhe do ciclo |
| `/app/scouting` | Histórico de scouting |
| `/app/scouting/new` | Nova sessão |
| `/app/scouting/sessions/:sessionId` | Observações da sessão |
| `/app/auditor` | Auditor Técnico |
| `/app/stewardship` | Plano e refúgio |
| `/app/education/stages` | Cartilha fenológica |
| `/app/education/targets/:targetId` | Detalhe do alvo |
| `/app/education/articles/:slug` | Artigo técnico |
| `/app/catalog/targets` | Catálogo de alvos |
| `/app/catalog/library` | Biblioteca e catálogo técnico |

O Auditor aceita contexto por query string:

```text
/app/auditor?cycleId=<uuid>&observationId=<uuid>&targetId=<uuid>
```
