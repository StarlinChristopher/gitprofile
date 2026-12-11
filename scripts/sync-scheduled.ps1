#requires -Version 5.1
<#
.SYNOPSIS
    Wrapper for scheduled syncing of the gitprofile tech-stack manifest.

.DESCRIPTION
    Runs detect-windows-tools.ps1 then sync-gitprofile.ps1. Intended to be
    triggered by Windows Task Scheduler so the GitHub tech-stack manifest
    stays in sync with the local machine automatically.

    All activity is scoped to C:\Users\Lenovo\Source\repos\gitprofile.
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = (Join-Path $env:USERPROFILE "Source\repos\gitprofile"),
    [string]$LogFile  = (Join-Path $env:USERPROFILE "Source\repos\gitprofile\logs\sync-scheduled.log")
)

$ErrorActionPreference = 'Continue'

function Write-Log {
    param([string]$Message)
    $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $line = "[$ts] $Message"
    if ($LogFile) {
        $null = New-Item -ItemType Directory -Path (Split-Path $LogFile -Parent) -Force -ErrorAction SilentlyContinue
        Add-Content -Path $LogFile -Value $line -Encoding UTF8
    }
    Write-Host $line
}

try {
    Write-Log "=== Scheduled sync started (RepoRoot=$RepoRoot) ==="

    # 1. Re-detect installed tools & refresh the manifest
    $detect = Join-Path $RepoRoot "scripts\detect-windows-tools.ps1"
    Write-Log "Running detect-windows-tools.ps1"
    & $detect -RepoRoot $RepoRoot
    if ($LASTEXITCODE -ne 0) {
        Write-Log "WARNING: detect-windows-tools.ps1 exited with code $LASTEXITCODE"
    }

    # 2. Commit + push any manifest changes to GitHub
    $sync = Join-Path $RepoRoot "scripts\sync-gitprofile.ps1"
    Write-Log "Running sync-gitprofile.ps1"
    & $sync -RepoRoot $RepoRoot -Message "chore: scheduled tech-stack sync [skip ci]"
    if ($LASTEXITCODE -ne 0) {
        Write-Log "ERROR: sync-gitprofile.ps1 exited with code $LASTEXITCODE"
        exit $LASTEXITCODE
    }

    Write-Log "=== Scheduled sync completed successfully ==="
    exit 0
}
catch {
    Write-Log "FATAL: $_"
    exit 1
}
