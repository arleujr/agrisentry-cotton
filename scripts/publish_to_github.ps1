[CmdletBinding()]
param(
    [string]$RepositoryName = "agrisentry-cotton",
    [ValidateSet("private", "public", "internal")]
    [string]$Visibility = "private",
    [string]$CommitMessage = "chore: initialize AgriSentry Cotton V2"
)

$ErrorActionPreference = "Stop"

if (Test-Path ".env") {
    Write-Host "Local .env found; .gitignore must keep it untracked." -ForegroundColor Yellow
}

if (-not (Test-Path ".git")) {
    git init
    git branch -M main
}

git add .

$forbidden = git diff --cached --name-only | Where-Object {
    $_ -match '(^|/)(\.env|\.env\.local)$' -or
    $_ -match '\.(pem|key|p12|pfx)$'
}

if ($forbidden) {
    throw "Sensitive files are staged: $($forbidden -join ', ')"
}

$hasCommit = git rev-parse --verify HEAD 2>$null
if ($LASTEXITCODE -ne 0) {
    git commit -m $CommitMessage
}
else {
    $changes = git diff --cached --name-only
    if ($changes) {
        git commit -m $CommitMessage
    }
}

$gh = Get-Command gh -ErrorAction SilentlyContinue
if (-not $gh) {
    Write-Host "GitHub CLI was not found." -ForegroundColor Yellow
    Write-Host "Create an empty repository and then run:"
    Write-Host "git remote add origin https://github.com/SEU-USUARIO/$RepositoryName.git"
    Write-Host "git push -u origin main"
    exit 0
}

$visibilityFlag = "--$Visibility"

gh repo create $RepositoryName `
    $visibilityFlag `
    --source . `
    --remote origin `
    --push

if ($LASTEXITCODE -ne 0) {
    throw "GitHub repository creation failed."
}

Write-Host "Repository published successfully." -ForegroundColor Green
