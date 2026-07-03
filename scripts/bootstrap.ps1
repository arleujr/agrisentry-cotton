[CmdletBinding()]
param(
    [switch]$NoCache,
    [switch]$SkipSeed
)

$ErrorActionPreference = "Stop"

function Assert-LastExitCode {
    param([Parameter(Mandatory = $true)][string]$Message)

    if ($LASTEXITCODE -ne 0) {
        throw $Message
    }
}

Write-Host "Preparing environment files..." -ForegroundColor Cyan

if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
}

if (-not (Test-Path ".\backend\.env")) {
    Copy-Item ".\backend\.env.example" ".\backend\.env"
}

if (-not (Test-Path ".\frontend\.env.local")) {
    Copy-Item ".\frontend\.env.example" ".\frontend\.env.local"
}

Write-Host "Starting PostgreSQL and Redis..." -ForegroundColor Cyan

docker compose up -d postgres redis
Assert-LastExitCode "Failed to start PostgreSQL and Redis."

Write-Host "Waiting for PostgreSQL..." -ForegroundColor Cyan

$databaseReady = $false

for ($attempt = 1; $attempt -le 60; $attempt++) {
    docker compose exec -T postgres `
        pg_isready -U mipd -d mipd *> $null

    if ($LASTEXITCODE -eq 0) {
        $databaseReady = $true
        break
    }

    Start-Sleep -Seconds 2
}

if (-not $databaseReady) {
    throw "PostgreSQL did not become ready."
}

Write-Host "Applying database migrations..." -ForegroundColor Cyan

& ".\scripts\database\migrate.ps1"
Assert-LastExitCode "Database migration script failed."

if (-not $SkipSeed) {
    Write-Host "Applying demonstration seed..." -ForegroundColor Cyan

    & ".\scripts\database\seed.ps1"
    Assert-LastExitCode "Database seed script failed."
}

$buildArguments = @("compose", "build")

if ($NoCache) {
    $buildArguments += "--no-cache"
}

Write-Host "Building the backend image only once..." -ForegroundColor Cyan

& docker @buildArguments api
Assert-LastExitCode "Backend image build failed."

Write-Host "Building the frontend image..." -ForegroundColor Cyan

& docker @buildArguments frontend
Assert-LastExitCode "Frontend image build failed."

Write-Host "Starting application services without rebuilding..." -ForegroundColor Cyan

docker compose up -d --no-build --no-deps `
    api `
    assessment-worker `
    dispatcher-worker `
    celery-beat `
    frontend

Assert-LastExitCode "Application services failed to start."

Write-Host "Waiting for the API..." -ForegroundColor Cyan

$apiReady = $false

for ($attempt = 1; $attempt -le 60; $attempt++) {
    try {
        $response = Invoke-RestMethod `
            -Uri "http://localhost:8000/v2/health/live" `
            -TimeoutSec 3

        if ($response.status -eq "ok") {
            $apiReady = $true
            break
        }
    }
    catch {
        Start-Sleep -Seconds 2
    }
}

docker compose ps -a

if (-not $apiReady) {
    Write-Host ""
    Write-Host "The API did not become healthy. Inspect with:" -ForegroundColor Yellow
    Write-Host "docker compose logs --tail=200 api"
    throw "API health check failed."
}

Write-Host ""
Write-Host "Local stack started successfully." -ForegroundColor Green
Write-Host "Frontend: http://localhost:5173"
Write-Host "Swagger:  http://localhost:8000/docs"
