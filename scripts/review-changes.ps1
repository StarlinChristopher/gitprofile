<#
.SYNOPSIS
  Read-only pre-handoff reviewer for GitProfile changes.
.DESCRIPTION
  Summarizes changed files, highlights risk areas, and prints the required validation checklist.
  Does not modify files or claim checks passed.
#>
[CmdletBinding()]
param(
  [switch]$StagedOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $repoRoot

function Write-Section([string]$Title) {
  Write-Host ''
  Write-Host "== $Title =="
}

Write-Section 'Scope'
if ($StagedOnly) {
  $nameOnly = @(git diff --cached --name-only)
  $diffStat = git diff --cached --stat
} else {
  $nameOnly = @((git diff --name-only) + (git diff --cached --name-only) + (git ls-files --others --exclude-standard) | Where-Object { $_ } | Sort-Object -Unique)
  $diffStat = $null
}

if ($nameOnly.Count -eq 0) {
  Write-Host 'No local changes detected.'
  exit 0
}

Write-Host 'Changed files:'
$nameOnly | ForEach-Object { Write-Host " - $_" }

if (-not $StagedOnly) {
  Write-Section 'Diff stat (unstaged)'
  git diff --stat
  Write-Section 'Diff stat (staged)'
  git diff --cached --stat
} else {
  Write-Section 'Diff stat (staged)'
  $diffStat
}

$patterns = @(
  @{ Name='Application code'; Pattern='^(src/|server/|gitprofile\.config\.ts$|vite\.config\.ts$|index\.html$)'; Risk='Requires lint, prettier, build, and full Playwright e2e.' },
  @{ Name='Tests'; Pattern='^(tests/|playwright\.config\.ts$)'; Risk='Run targeted/affected Playwright tests; run full e2e for app-code changes.' },
  @{ Name='CI/Deploy'; Pattern='^(\.github/workflows/|Dockerfile$|docker-compose\.yml$|nginx/)'; Risk='Validate build/deploy path impact; avoid breaking Pages/Docker parity.' },
  @{ Name='Agent/skill instructions'; Pattern='^(AGENTS\.md$|CLAUDE\.md$|GEMINI\.md$|\.github/|\.agents/|\.codex/|\.opencode/|\.cursor/|\.windsurf/|\.continue/|\.junie/|\.roo/|\.clinerules|opencode\.json$)'; Risk='Keep instructions consistent; run maintenance check script.' },
  @{ Name='Dependencies'; Pattern='^(package\.json$|package-lock\.json$)'; Risk='Run npm audit as appropriate and full required checks for app impact.' },
  @{ Name='Docs'; Pattern='\.md$'; Risk='Ensure docs match actual scripts/config/workflows.' }
)

Write-Section 'Risk review'
$matched = @{}
foreach ($file in $nameOnly) {
  foreach ($p in $patterns) {
    if ($file -replace '\\','/' -match $p.Pattern) {
      if (-not $matched.ContainsKey($p.Name)) { $matched[$p.Name] = $p.Risk }
    }
  }
}
if ($matched.Count -eq 0) {
  Write-Host 'No categorized risk areas detected (review manually).'
} else {
  foreach ($k in $matched.Keys) {
    Write-Host ("- {0}: {1}" -f $k, $matched[$k])
  }
}

$hasAppCode = $nameOnly | Where-Object { $_ -replace '\\','/' -match '^(src/|server/|gitprofile\.config\.ts$|vite\.config\.ts$|index\.html$)' }
$hasAgentDocs = $nameOnly | Where-Object { $_ -replace '\\','/' -match '^(AGENTS\.md$|CLAUDE\.md$|GEMINI\.md$|\.github/|\.agents/|\.codex/|\.opencode/|\.cursor/|\.windsurf/|\.continue/|\.junie/|\.roo/|\.clinerules|opencode\.json$|scripts/.*\.ps1$)' }

Write-Section 'Required checks'
if ($hasAppCode) {
  Write-Host '[REQUIRED] npm run lint'
  Write-Host '[REQUIRED] npm run prettier'
  Write-Host '[REQUIRED] npm run build'
  Write-Host '[REQUIRED] npm run test:e2e'
} else {
  Write-Host 'No application-code changes detected. Required app-code check quartet not triggered by this diff.'
}
if ($hasAgentDocs) {
  Write-Host '[RECOMMENDED] powershell -ExecutionPolicy Bypass -File scripts/check-maintenance.ps1'
}
Write-Host ''
Write-Host 'Reviewer note: this tool only summarizes; it does not run checks or verify behavior.'
