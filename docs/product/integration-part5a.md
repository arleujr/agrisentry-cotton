# Integração com a Parte 5A

## Variáveis para backend real

```dotenv
VITE_API_BASE_URL=http://localhost:8000
VITE_USE_MOCK_API=false
VITE_AUTO_GUEST_LOGIN=true
VITE_USE_TRUSTED_HEADERS=false
```

Para desenvolvimento com headers confiáveis:

```dotenv
VITE_USE_TRUSTED_HEADERS=true
VITE_TRUSTED_ORGANIZATION_ID=b2222222-2222-4222-8222-222222222222
VITE_TRUSTED_USER_ID=a1111111-1111-4111-8111-111111111111
```

## Estratégia segura no repositório atual

```text
cottonweed/
  backend/
  frontend/       interface atual
  frontend-v2/    Parte 5B
```

Instalação:

```powershell
& ".\scripts\install_into_project.ps1" `
  -ProjectRoot "C:\Users\junio\OneDrive\Documentos\Arleu\cottonweed"
```

A instalação não sobrescreve o frontend atual por padrão.

## Fluxo real do Auditor

```text
Vue
  → POST /v2/crop-cycles/{id}/application-assessments
  → 202 QUEUED
  → polling do status
  → GET do detalhe ao concluir
  → renderização de candidatos e checks
```

## CORS

O backend deve permitir a origem do frontend, por exemplo:

```text
http://localhost:5173
```

## Vercel

Configure as variáveis `VITE_*` no projeto antes do build. Como são
variáveis do Vite, elas ficam incorporadas ao bundle.
