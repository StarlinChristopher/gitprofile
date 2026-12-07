<#
.SYNOPSIS
  Shows a read-only GitProfile workspace status summary (git, toolchain, stack versions, maintenance signals).
#>
[CmdletBinding()]
param(
  [switch]$IncludeDiffStat
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $repoRoot

function Write-Section([string]$Title) {
  Write-Host ''
  Write-Host "== $Title =="
}

Write-Section 'Repository'
Write-Host "Root: $repoRoot"
try {
  $branch = (& git rev-parse --abbrev-ref HEAD 2>$null)
  $commit = (& git rev-parse --short HEAD 2>$null)
  Write-Host "Branch: $branch"
  Write-Host "Commit: $commit"
} catch {
  Write-Host "Git info unavailable: $($_.Exception.Message)"
}

Write-Section 'Working tree'
& git status --short
if ($IncludeDiffStat) {
  Write-Host ''
  Write-Host '-- Diff stat (unstaged) --'
  & git diff --stat
  Write-Host ''
  Write-Host '-- Diff stat (staged) --'
  & git diff --cached --stat
}

Write-Section 'Toolchain'
try { Write-Host ("Node: {0}" -f (& node --version 2>$null)) } catch { Write-Host 'Node: not found' }
try { Write-Host ("npm:  {0}" -f (& npm --version 2>$null)) } catch { Write-Host 'npm: not found' }
try { Write-Host ("git:  {0}" -f ((& git --version 2>$null))) } catch { Write-Host 'git: not found' }

Write-Section 'Tech stack (package.json)'
if (Test-Path -LiteralPath 'package.json') {
  $pkg = Get-Content -LiteralPath 'package.json' -Raw | ConvertFrom-Json
  Write-Host ("Package: {0}@{1}" -f $pkg.name, $pkg.version)
  $names = @('react','react-dom','vite','typescript','tailwindcss','daisyui','@playwright/test','eslint','prettier','express')
  foreach ($name in $names) {
    $v = $null
    if ($pkg.dependencies -and $pkg.dependencies.PSObject.Properties[$name]) { $v = $pkg.dependencies.$name }
    if (-not $v -and $pkg.devDependencies -and $pkg.devDependencies.PSObject.Properties[$name]) { $v = $pkg.devDependencies.$name }
    if ($v) { Write-Host ("{0}: {1}" -f $name, $v) }
  }
} else {
  Write-Host 'package.json not found.'
}

Write-Section 'Maintenance hints'
Write-Host 'Run scripts/check-maintenance.ps1 for agent/skill/dependency consistency checks.'
Write-Host 'Run scripts/review-changes.ps1 before handoff to summarize risk and required checks.'
Write-Host 'App-code changes require: npm run lint; npm run prettier; npm run build; npm run test:e2e.'
