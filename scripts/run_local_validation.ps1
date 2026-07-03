[CmdletBinding()]
param(
    [switch]$SkipImages
)

$ErrorActionPreference = "Stop"

function Assert-LastExitCode {
    param([Parameter(Mandatory = $true)][string]$Message)

    if ($LASTEXITCODE -ne 0) {
        throw $Message
    }
}

Write-Host "Checking running services..." -ForegroundColor Cyan
docker compose ps -a
Assert-LastExitCode "Docker Compose status check failed."

Write-Host ""
Write-Host "Checking API health..." -ForegroundColor Cyan

$live = Invoke-RestMethod `
    -Uri "http://localhost:8000/v2/health/live" `
    -TimeoutSec 10

$ready = Invoke-RestMethod `
    -Uri "http://localhost:8000/v2/health/ready" `
    -TimeoutSec 10

if ($live.status -ne "ok") {
    throw "Liveness endpoint did not return status=ok."
}

if ($ready.status -ne "ok") {
    throw "Readiness endpoint did not return status=ok."
}

Write-Host "API live and ready." -ForegroundColor Green

Write-Host ""
Write-Host "Checking database migrations and seed..." -ForegroundColor Cyan

docker compose exec -T postgres `
    psql -U mipd -d mipd `
    -v ON_ERROR_STOP=1 `
    -c @"
SELECT version
FROM audit.schema_migrations
WHERE version IN (
    '001_mipd_algodao_schema',
    '039_v2_operational_api_education',
    '041_v2_mipd_schema_permissions'
)
ORDER BY version;

SELECT count(*) AS fields
FROM mipd.fields;

SELECT count(*) AS organizations
FROM mipd.organizations;

SELECT count(*) AS articles
FROM education.knowledge_articles;
"@

Assert-LastExitCode "Database smoke assertions failed."

Write-Host ""
Write-Host "Checking frontend HTTP response..." -ForegroundColor Cyan

$frontendResponse = Invoke-WebRequest `
    -Uri "http://localhost:5173" `
    -TimeoutSec 10 `
    -UseBasicParsing

if ($frontendResponse.StatusCode -ne 200) {
    throw "Frontend did not return HTTP 200."
}

if ($frontendResponse.Content -notmatch "AgriSentry") {
    throw "Frontend HTML does not contain the AgriSentry title."
}

Write-Host "Frontend returned HTTP 200." -ForegroundColor Green

if (-not $SkipImages) {
    Write-Host ""
    Write-Host "Building and testing the backend test image..." -ForegroundColor Cyan

    docker build `
        -f .\backend\Dockerfile.test `
        -t agrisentry-cotton-backend:test `
        .

    Assert-LastExitCode "Backend test image build failed."

    docker run --rm `
        agrisentry-cotton-backend:test `
        pytest -q

    Assert-LastExitCode "Backend pytest failed."

    docker run --rm `
        agrisentry-cotton-backend:test `
        ruff check app tests

    Assert-LastExitCode "Backend Ruff failed."

    docker run --rm `
        agrisentry-cotton-backend:test `
        mypy `
        app/schemas `
        app/services/hashing.py `
        app/services/i18n.py `
        app/decision/models.py

    Assert-LastExitCode "Backend targeted mypy failed."

    Write-Host ""
    Write-Host "Building the frontend build-stage image..." -ForegroundColor Cyan

    docker build `
        --target build `
        -t agrisentry-cotton-frontend:test `
        .\frontend

    Assert-LastExitCode "Frontend test image build failed."

    docker run --rm `
        agrisentry-cotton-frontend:test `
        npm run typecheck

    Assert-LastExitCode "Frontend typecheck failed."

    docker run --rm `
        agrisentry-cotton-frontend:test `
        npm run test

    Assert-LastExitCode "Frontend tests failed."

    docker run --rm `
        agrisentry-cotton-frontend:test `
        npm run build

    Assert-LastExitCode "Frontend production build failed."
}

Write-Host ""
Write-Host "All requested local checks passed." -ForegroundColor Green

