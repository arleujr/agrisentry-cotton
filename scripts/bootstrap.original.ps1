[CmdletBinding()]
param([switch]$NoBuild)

$ErrorActionPreference = "Stop"

if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
}

if (-not (Test-Path ".\backend\.env")) {
    Copy-Item ".\backend\.env.example" ".\backend\.env"
}

if (-not (Test-Path ".\frontend\.env.local")) {
    Copy-Item ".\frontend\.env.example" ".\frontend\.env.local"
}

if ($NoBuild) {
    docker compose up -d
}
else {
    docker compose up --build -d
}

if ($LASTEXITCODE -ne 0) {
    throw "Docker Compose failed."
}

docker compose ps
Write-Host "Frontend: http://localhost:5173" -ForegroundColor Green
Write-Host "Swagger:  http://localhost:8000/docs" -ForegroundColor Green
