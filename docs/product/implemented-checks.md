# Estado do primeiro motor de checks

## Executáveis nesta entrega

| Check | Estado |
|---|---|
| INPUT_COMPLETENESS | Implementado |
| CROP_CYCLE_STATE | Implementado |
| CULTIVAR_VERIFICATION | Implementado |
| TECHNOLOGY_STACK_VERIFICATION | Implementado |
| ACTION_THRESHOLD | Implementado para operadores e métricas já modelados |
| PRODUCT_REGISTRATION | Implementado |
| LABEL_USE_PATTERN | Implementado |
| PHENOLOGY_WINDOW | Implementado para DAE |
| TARGET_EFFECTIVENESS | Implementado pela existência de regra publicada |
| TRAIT_COMPATIBILITY | Implementado |
| STACK_APPLICATION_MODE | Implementado |
| STACK_CUTOFF | Implementado para DAE |
| MIXTURE_COMPATIBILITY | Implementado para misturas solicitadas |
| WEATHER_WINDOW | Recebe snapshot, sem inventar limites agronômicos |
| APPLICATION_HISTORY | Implementado para máximo e intervalo |
| CARRYOVER | Implementado entre ciclos do mesmo talhão |
| STEWARDSHIP_PROGRAM | Implementado |
| REFUGE_AREA | Implementado |
| REFUGE_DISTANCE | Implementado |
| REFUGE_CONFIGURATION | Parcial |
| BT_TARGET_PROFILE | Implementado |
| RESISTANCE_MANAGEMENT | Alerta inicial |
| INTEGRATED_ALTERNATIVES | Implementado |
| TENANT_AUTHORIZATION | Executado por autenticação + RLS |

## Decisões deliberadamente não inventadas

O código não contém valores fixos para:

- velocidade máxima do vento;
- temperatura;
- umidade;
- percentual de refúgio;
- distância máxima;
- doses;
- limites de pragas;
- intervalos de segurança.

Esses valores precisam vir de regras publicadas e versionadas no catálogo.

## Expansões necessárias

- regras climáticas versionadas;
- comparação por código de estádio além de DAE;
- configuração espacial completa do refúgio;
- rotação quantitativa de mecanismo de ação;
- cálculo de dose;
- WebSockets ou SSE;
- invalidação de cache por evento de catálogo;
- importadores Agrofit, RNC e CTNBio.
