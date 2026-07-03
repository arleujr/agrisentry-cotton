# Execução e deploy

## Desenvolvimento local

```powershell
Copy-Item .\frontend\.env.example .\frontend\.env.local
& ".\scripts\run_part5b.ps1" -Install
```

Aplicação:

```text
http://localhost:5173
```

## Validação

```powershell
& ".\scripts\validate_part5b.ps1" -Install
```

## Docker com modo demonstração

```powershell
Copy-Item `
  .\docker\.env.compose.example `
  .\docker\.env

docker compose `
  --env-file .\docker\.env `
  -f .\docker\docker-compose.frontend.yml `
  up --build -d
```

## Docker conectado à API

Em `docker/.env`:

```dotenv
VITE_API_BASE_URL=http://localhost:8000
VITE_USE_MOCK_API=false
```

Depois reconstrua a imagem, pois as variáveis Vite são de build.

## Vercel

- Root Directory: `frontend`
- Build Command: `npm run build`
- Output Directory: `dist`
- Framework Preset: Vite

O `vercel.json` já contém o rewrite para o Vue Router.

## Nginx

O container final serve arquivos estáticos e usa fallback para
`index.html`. O endpoint de saúde é:

```http
GET /health
```
