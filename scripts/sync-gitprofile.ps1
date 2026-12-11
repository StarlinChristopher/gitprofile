#requires -Version 5.1
<#
.SYNOPSIS
    Commit + push the gitprofile tech-stack manifest to GitHub.
    All git operations are scoped to the local repo only.

.DESCRIPTION
    Stages tech-stack.manifest.json (plus any tracked changes you pass in),
    commits, and pushes to origin/main. Designed to run from Windows
    PowerShell 5.1 — no .NET SDK required.

.PARAMETER RepoRoot
    Path to the gitprofile repository. Defaults to %USERPROFILE%\Source\repos\gitprofile.

.PARAMETER Message
    Commit message. Default: "chore: sync local tech-stack manifest [skip ci]"

.PARAMETER Path
    Extra file paths (relative to RepoRoot) to stage in addition to the manifest.

.EXAMPLE
    .\scripts\sync-gitprofile.ps1

.EXAMPLE
    .\scripts\sync-gitprofile.ps1 -Message "chore: update tech stack" -Path "README.md"
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = (Join-Path $env:USERPROFILE "Source\repos\gitprofile"),
    [string]$Message  = "chore: sync local tech-stack manifest [skip ci]",
    [string[]]$Path   = @()
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not (Test-Path $RepoRoot -PathType Container)) {
    Write-Error "Repo root not found: $RepoRoot"
    exit 1
}

Push-Location $RepoRoot
try {
    # 1. Stage the manifest
    git add tech-stack.manifest.json | Out-Null

    # 2. Stage any extra requested paths (kept inside the repo root)
    foreach ($p in $Path) {
        $resolved = Resolve-Path -Path (Join-Path $RepoRoot $p) -ErrorAction SilentlyContinue
        if ($resolved) {
            $rel = [System.IO.Path]::GetRelativePath($RepoRoot, $resolved.Path)
            git add $rel | Out-Null
        }
    }

    # 3. Abort if nothing changed
    $status = git status --porcelain
    if ([string]::IsNullOrWhiteSpace($status)) {
        Write-Host "Nothing to commit."
        exit 0
    }

    # 4. Commit + push (scoped to this repo only)
    git commit -m $Message | Out-Null
    git push origin HEAD | Out-Null

    Write-Host "Synced tech-stack manifest to GitHub (origin/main)."
}
finally {
    Pop-Location
}
exit 0
