[CmdletBinding()]
param(
    [string]$ComposeFile = "docker-compose.yml",
    [string]$SeedFile = ".\database\seeds\040_v2_demo_operational_education.sql",
    [string]$PostgresService = "postgres",
    [string]$Database = "mipd",
    [string]$DatabaseUser = "mipd"
)

$ErrorActionPreference = "Stop"

$ready = docker compose -f $ComposeFile exec -T $PostgresService `
    psql -U $DatabaseUser -d $Database -Atc `
    "SELECT EXISTS (SELECT 1 FROM audit.schema_migrations WHERE version = '041_v2_mipd_schema_permissions')::text;"

if ($LASTEXITCODE -ne 0 -or (($ready | Out-String).Trim()) -notin @("true", "t")) {
    throw "Migration 041 must be applied before the seed."
}

$alreadySeeded = docker compose -f $ComposeFile exec -T $PostgresService `
    psql -U $DatabaseUser -d $Database -Atc `
    "SELECT EXISTS (SELECT 1 FROM mipd.organizations WHERE slug = 'agrisentry-demo')::text;"

if ($LASTEXITCODE -ne 0) {
    throw "Failed to verify the demonstration seed."
}

if ((($alreadySeeded | Out-String).Trim()) -in @("true", "t")) {
    Write-Host "Demonstration seed already present; skipping." -ForegroundColor DarkGray
    exit 0
}

$seedName = Split-Path $SeedFile -Leaf
$containerPath = "/tmp/$seedName"

docker compose -f $ComposeFile cp $SeedFile "${PostgresService}:$containerPath"
if ($LASTEXITCODE -ne 0) {
    throw "Failed to copy the seed."
}

docker compose -f $ComposeFile exec -T $PostgresService `
    psql -U $DatabaseUser -d $Database `
    -v ON_ERROR_STOP=1 `
    -f $containerPath

if ($LASTEXITCODE -ne 0) {
    throw "Failed to apply the seed."
}

Write-Host "Demonstration seed completed." -ForegroundColor Green
