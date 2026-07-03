[CmdletBinding()]
param(
    [string]$ComposeFile = "docker-compose.yml",
    [string]$MigrationDirectory = ".\database\migrations",
    [string]$PostgresService = "postgres",
    [string]$Database = "mipd",
    [string]$DatabaseUser = "mipd"
)

$ErrorActionPreference = "Stop"

function Invoke-Scalar {
    param([Parameter(Mandatory = $true)][string]$Sql)

    $result = docker compose -f $ComposeFile exec -T $PostgresService `
        psql -U $DatabaseUser -d $Database -Atc $Sql

    if ($LASTEXITCODE -ne 0) {
        throw "PostgreSQL verification query failed."
    }

    return (($result | Out-String).Trim())
}

function Apply-Migration {
    param([Parameter(Mandatory = $true)][System.IO.FileInfo]$Migration)

    $containerPath = "/tmp/$($Migration.Name)"
    Write-Host "Applying $($Migration.Name)..." -ForegroundColor Cyan

    docker compose -f $ComposeFile cp `
        $Migration.FullName `
        "${PostgresService}:$containerPath"

    if ($LASTEXITCODE -ne 0) {
        throw "Failed to copy $($Migration.Name)."
    }

    docker compose -f $ComposeFile exec -T $PostgresService `
        psql -U $DatabaseUser -d $Database `
        -v ON_ERROR_STOP=1 `
        -f $containerPath

    if ($LASTEXITCODE -ne 0) {
        throw "Migration failed: $($Migration.Name)"
    }
}

$base = Invoke-Scalar "SELECT (to_regclass('mipd.users') IS NOT NULL)::text;"
$baseMigration = Get-Item (Join-Path $MigrationDirectory "001_mipd_algodao_schema.sql")

if ($base -notin @("true", "t")) {
    Apply-Migration $baseMigration
}
else {
    Write-Host "Skipping 001: base schema already exists." -ForegroundColor DarkGray
}

$migrations = Get-ChildItem $MigrationDirectory -Filter "*.sql" | Sort-Object Name

foreach ($migration in $migrations) {
    $version = $migration.BaseName

    if ($version -eq "001_mipd_algodao_schema") {
        continue
    }

    $ledger = Invoke-Scalar "SELECT (to_regclass('audit.schema_migrations') IS NOT NULL)::text;"
    if ($ledger -in @("true", "t")) {
        $applied = Invoke-Scalar "SELECT EXISTS (SELECT 1 FROM audit.schema_migrations WHERE version = '$version')::text;"
        if ($applied -in @("true", "t")) {
            Write-Host "Skipping $($migration.Name): already applied." -ForegroundColor DarkGray
            continue
        }
    }

    Apply-Migration $migration

    if ($version -eq "010_v2_foundation_extensions_schemas") {
        docker compose -f $ComposeFile exec -T $PostgresService `
            psql -U $DatabaseUser -d $Database `
            -v ON_ERROR_STOP=1 `
            -c "INSERT INTO audit.schema_migrations (version, description) VALUES ('001_mipd_algodao_schema', 'Initial MIPD-Algodao schema') ON CONFLICT (version) DO NOTHING;"

        if ($LASTEXITCODE -ne 0) {
            throw "Failed to register migration 001."
        }
    }
}

Write-Host "Database migrations completed." -ForegroundColor Green
