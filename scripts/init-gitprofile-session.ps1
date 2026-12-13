# GitProfile session initialization script
# Run this at the start of every session to keep agent skills synced.
# Usage: .\scripts\init-gitprofile-session.ps1

$ErrorActionPreference = 'Stop'
$root = Resolve-Path "$PSScriptRoot/.."

Write-Host "=== GitProfile session init ===" -ForegroundColor Cyan

# 1. Ensure the read-only local MCP server (gitprofile-local) is running on https://127.0.0.1:8765/mcp
Write-Host "[1/4] Ensuring local MCP server (gitprofile-local)..." -ForegroundColor Yellow
$mcpPort = 8765
$healthUrl = "https://127.0.0.1:$mcpPort/healthz"
$outLog = Join-Path $root "logs/gitprofile-local-mcp.out.log"
$errLog = Join-Path $root "logs/gitprofile-local-mcp.err.log"

function Test-McpHealth {
    param([string]$Url)
    try {
        $response = Invoke-WebRequest -Method Get -Uri $Url -SkipCertificateCheck -TimeoutSec 2 -UseBasicParsing -ErrorAction Stop
        return $response.StatusCode -eq 200
    } catch {
        return $false
    }
}

if (-not (Test-McpHealth $healthUrl)) {
    Write-Host "  Local MCP server not reachable; starting 'npm run agent:local:serve' ..." -ForegroundColor Cyan
    Start-Process -FilePath "npm" -ArgumentList @("run", "agent:local:serve") -WorkingDirectory $root -WindowStyle Hidden -RedirectStandardOutput $outLog -RedirectStandardError $errLog
    Start-Sleep -Seconds 3
    if (Test-McpHealth $healthUrl) {
        Write-Host "  Local MCP server is running at https://127.0.0.1:$mcpPort/mcp" -ForegroundColor Green
    } else {
        Write-Host "  Local MCP server did not become healthy. Check $errLog" -ForegroundColor Yellow
    }
} else {
    Write-Host "  Local MCP server already running at https://127.0.0.1:$mcpPort/mcp" -ForegroundColor Green
}

# 2. Sync canonical agent skills to all client adapters (Claude/Cline, Continue, Junie)
Write-Host "[2/4] Syncing agent skills..." -ForegroundColor Yellow
& npm run agent:skills:setup
if ($LASTEXITCODE -ne 0) { Write-Host "Skill sync failed." -ForegroundColor Red; exit 1 }

# 3. Validate skill distribution across adapters
Write-Host "[3/4] Validating agent skills..." -ForegroundColor Yellow
& npm run agent:skills:check
if ($LASTEXITCODE -ne 0) { Write-Host "Skill check failed." -ForegroundColor Red; exit 1 }

# 4. Validate MCP server configs across all clients
Write-Host "[4/4] Validating MCP configs..." -ForegroundColor Yellow
& npm run agent:configs:check
if ($LASTEXITCODE -ne 0) { Write-Host "MCP config check failed." -ForegroundColor Red; exit 1 }

Write-Host "=== GitProfile session init complete ===" -ForegroundColor Green
