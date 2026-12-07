<#
.SYNOPSIS
  Checks GitProfile repository maintenance signals: tech stack versions, agent/skill consistency, and dependency status.
.DESCRIPTION
  Read-only by default. Reports:
  - Detected runtime/tool versions (Node, npm) and key package versions from package.json.
  - Presence/consistency of agent and skill instruction files across supported platforms.
  - Optional dependency checks (npm outdated / npm audit) when requested.
  - Optional package update action (npm update) only when explicitly requested.

  Exit code is non-zero when structural consistency checks fail.
#>
[CmdletBinding()]
param(
  [switch]$CheckOutdated,
  [switch]$CheckAudit,
  [switch]$ApplyPackageUpdates
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $repoRoot

$failures = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Write-Section([string]$Title) {
  Write-Host ''
  Write-Host "== $Title =="
}

function Add-Failure([string]$Message) {
  $script:failures.Add($Message)
  Write-Host "[FAIL] $Message" -ForegroundColor Red
}

function Add-Warning([string]$Message) {
  $script:warnings.Add($Message)
  Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Add-Ok([string]$Message) {
  Write-Host "[OK] $Message" -ForegroundColor Green
}

function Read-JsonFile([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
  return Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
}

function Get-PackageVersion($pkgJson, [string]$Name, [string]$Section) {
  $sectionObj = $pkgJson.$Section
  if ($null -eq $sectionObj) { return $null }
  $prop = $sectionObj.PSObject.Properties[$Name]
  if ($null -eq $prop) { return $null }
  return [string]$prop.Value
}

Write-Section 'Tech stack (detected)'
$pkg = Read-JsonFile (Join-Path $repoRoot 'package.json')
if ($null -eq $pkg) {
  Add-Failure 'package.json not found or invalid.'
} else {
  $node = $null
  $npm = $null
  try { $node = (& node --version 2>$null) } catch { $node = $null }
  try { $npm = (& npm --version 2>$null) } catch { $npm = $null }
  Write-Host ("Node: {0}" -f ($(if ($node) { $node } else { 'not found' })))
  Write-Host ("npm:  {0}" -f ($(if ($npm) { $npm } else { 'not found' })))
  Write-Host ("Package: {0}@{1}" -f $pkg.name, $pkg.version)

  $keys = @(
    @{ Name='react'; Section='dependencies' },
    @{ Name='react-dom'; Section='dependencies' },
    @{ Name='vite'; Section='devDependencies' },
    @{ Name='typescript'; Section='devDependencies' },
    @{ Name='tailwindcss'; Section='devDependencies' },
    @{ Name='daisyui'; Section='devDependencies' },
    @{ Name='@playwright/test'; Section='devDependencies' },
    @{ Name='eslint'; Section='devDependencies' },
    @{ Name='prettier'; Section='devDependencies' },
    @{ Name='axios'; Section='devDependencies' },
    @{ Name='express'; Section='dependencies' }
  )
  foreach ($k in $keys) {
    $v = Get-PackageVersion $pkg $k.Name $k.Section
    if ($null -eq $v) { Add-Warning "Missing expected package '$($k.Name)' in $($k.Section)." }
    else { Write-Host ("{0}: {1}" -f $k.Name, $v) }
  }
}

Write-Section 'Agent / skill structure'
$requiredPaths = @(
  'AGENTS.md',
  'CLAUDE.md',
  'GEMINI.md',
  '.github/copilot-instructions.md',
  '.codex/config.toml',
  'opencode.json',
  '.aider.conf.yml',
  '.junie/guidelines.md'
)

foreach ($rel in $requiredPaths) {
  if (Test-Path -LiteralPath (Join-Path $repoRoot $rel) -PathType Leaf) { Add-Ok $rel }
  else { Add-Failure "Missing required agent instruction file: $rel" }
}

$skillDirs = @('project-maintenance','portfolio-configuration','browser-testing','deployment-operations')
foreach ($skill in $skillDirs) {
  $skillFile = Join-Path $repoRoot ".agents/skills/$skill/SKILL.md"
  if (Test-Path -LiteralPath $skillFile -PathType Leaf) { Add-Ok ".agents/skills/$skill/SKILL.md" }
  else { Add-Failure "Missing skill: .agents/skills/$skill/SKILL.md" }
}

# Platform rule files that should exist (lightweight pointers/imports)
$platformRules = @(
  '.clinerules/01-gitprofile.md',
  '.cursor/rules/gitprofile.mdc',
  '.windsurf/rules/gitprofile.md',
  '.continue/rules/gitprofile.md',
  '.roo/rules/gitprofile.md',
  '.junie/AGENTS.md',
  '.vscode/mcp.json'
)
foreach ($rel in $platformRules) {
  if (Test-Path -LiteralPath (Join-Path $repoRoot $rel) -PathType Leaf) { Add-Ok $rel }
  else { Add-Warning "Missing platform rule file: $rel" }
}

# Agent role parity across platforms
$roles = @('project-explorer','feature-implementer','code-reviewer','test-specialist')
foreach ($role in $roles) {
  $codex = Join-Path $repoRoot ".codex/agents/$role.toml"
  $opencode = Join-Path $repoRoot ".opencode/agents/$role.md"
  if (Test-Path -LiteralPath $codex -PathType Leaf) { Add-Ok ".codex/agents/$role.toml" } else { Add-Failure "Missing Codex agent: .codex/agents/$role.toml" }
  if (Test-Path -LiteralPath $opencode -PathType Leaf) { Add-Ok ".opencode/agents/$role.md" } else { Add-Failure "Missing OpenCode agent: .opencode/agents/$role.md" }
}
# GitHub Copilot agent names use a different naming scheme; check the known set.
$copilotAgents = @('gitprofile-explorer.agent.md','gitprofile-implementer.agent.md','gitprofile-reviewer.agent.md','gitprofile-test.agent.md')
foreach ($name in $copilotAgents) {
  $p = Join-Path $repoRoot ".github/agents/$name"
  if (Test-Path -LiteralPath $p -PathType Leaf) { Add-Ok ".github/agents/$name" } else { Add-Failure "Missing Copilot agent: .github/agents/$name" }
}

# Ensure skills are referenced by OpenCode config
$opencode = Read-JsonFile (Join-Path $repoRoot 'opencode.json')
if ($null -ne $opencode) {
  $skills = @($opencode.skills)
  if ($skills -contains './.agents/skills') { Add-Ok 'opencode.json references ./.agents/skills' }
  else { Add-Warning 'opencode.json does not reference ./.agents/skills; OpenCode may not load project skills.' }
}

# Check AGENTS.md mentions key stack facts (lightweight drift guard)
$agentsMdPath = Join-Path $repoRoot 'AGENTS.md'
if (Test-Path -LiteralPath $agentsMdPath) {
  $agentsMd = Get-Content -LiteralPath $agentsMdPath -Raw
  $stackChecks = @(
    @{ Label='Node.js 22 mentioned'; Pattern='Node\.js 22' },
    @{ Label='Playwright mentioned'; Pattern='Playwright' },
    @{ Label='Vite mentioned'; Pattern='Vite' },
    @{ Label='React mentioned'; Pattern='React' },
    @{ Label='Tailwind/daisyUI mentioned'; Pattern='daisyUI|Tailwind' }
  )
  foreach ($c in $stackChecks) {
    if ($agentsMd -match $c.Pattern) { Add-Ok "AGENTS.md: $($c.Label)" }
    else { Add-Warning "AGENTS.md: missing expected mention ($($c.Label))." }
  }
}

Write-Section 'Endpoint consistency'
$readText = {
  param([string]$RelativePath)
  $full = Join-Path $repoRoot $RelativePath
  if (Test-Path -LiteralPath $full -PathType Leaf) { return Get-Content -LiteralPath $full -Raw }
  return $null
}

$configText = & $readText 'gitprofile.config.ts'
$viteText = & $readText 'vite.config.ts'
$apiText = & $readText 'server/dev-api.ts'
$nginxText = & $readText 'nginx/default.conf'
$composeText = & $readText 'docker-compose.yml'
$playwrightText = & $readText 'playwright.config.ts'

$baseMatch = if ($configText) { [regex]::Match($configText, "base:\s*'([^']+)'") } else { $null }
$basePath = if ($baseMatch -and $baseMatch.Success) { $baseMatch.Groups[1].Value } else { $null }
if ($basePath) { Add-Ok "Configured base: $basePath" } else { Add-Failure 'Could not read base from gitprofile.config.ts.' }

$devPortMatch = if ($viteText) { [regex]::Match($viteText, "port:\s*Number\(process\.env\.VITE_PORT\)\s*\|\|\s*(\d+)") } else { $null }
$devPort = if ($devPortMatch -and $devPortMatch.Success) { $devPortMatch.Groups[1].Value } else { $null }
if ($devPort) { Add-Ok "Vite dev port: $devPort" } else { Add-Failure 'Could not read Vite dev port from vite.config.ts.' }

$proxyMatch = if ($viteText) { [regex]::Match($viteText, "target:\s*'http://127\.0\.0\.1:(\d+)'") } else { $null }
$proxyPort = if ($proxyMatch -and $proxyMatch.Success) { $proxyMatch.Groups[1].Value } else { $null }
if ($proxyPort) { Add-Ok "Vite proxy target port: $proxyPort" } else { Add-Failure 'Could not read Vite proxy target from vite.config.ts.' }

$apiPortMatch = if ($apiText) { [regex]::Match($apiText, 'API_PORT\s*\?\?\s*(\d+)') } else { $null }
$apiPort = if ($apiPortMatch -and $apiPortMatch.Success) { $apiPortMatch.Groups[1].Value } else { $null }
if ($apiPort) { Add-Ok "API default port: $apiPort" } else { Add-Failure 'Could not read API_PORT default from server/dev-api.ts.' }

$apiHostMatch = if ($apiText) { [regex]::Match($apiText, "API_HOST\s*\?\?\s*'([^']+)'") } else { $null }
$apiHost = if ($apiHostMatch -and $apiHostMatch.Success) { $apiHostMatch.Groups[1].Value } else { $null }
if ($apiHost) { Add-Ok "API default host: $apiHost" }

if ($proxyPort -and $apiPort -and $proxyPort -ne $apiPort) {
  Add-Failure "Vite proxy port $proxyPort does not match API port $apiPort."
}

$nginxProxyMatch = if ($nginxText) { [regex]::Match($nginxText, 'proxy_pass\s+http://app:(\d+)/api/github/;') } else { $null }
$nginxPort = if ($nginxProxyMatch -and $nginxProxyMatch.Success) { $nginxProxyMatch.Groups[1].Value } else { $null }
if ($nginxPort) {
  Add-Ok "Nginx API proxy target: app:$nginxPort"
  if ($apiPort -and $nginxPort -ne $apiPort) { Add-Failure "Nginx proxy port $nginxPort does not match API port $apiPort." }
} else { Add-Failure 'Could not read Nginx proxy_pass target from nginx/default.conf.' }

$composePortMatch = if ($composeText) { [regex]::Match($composeText, '(\d+):80') } else { $null }
$composePort = if ($composePortMatch -and $composePortMatch.Success) { $composePortMatch.Groups[1].Value } else { $null }
if ($composePort) { Add-Ok "Compose published Nginx port: $composePort" } else { Add-Failure 'Could not read published Nginx port from docker-compose.yml.' }

$playwrightUrlMatch = if ($playwrightText) { [regex]::Match($playwrightText, "url:\s*'http://127\.0\.0\.1:(\d+)(/[^']*)?'") } else { $null }
if ($playwrightUrlMatch -and $playwrightUrlMatch.Success) {
  $pwPort = $playwrightUrlMatch.Groups[1].Value
  $pwPath = $playwrightUrlMatch.Groups[2].Value
  Add-Ok "Playwright web server: 127.0.0.1:$pwPort$pwPath"
  if ($devPort -and $pwPort -ne $devPort) { Add-Failure "Playwright port $pwPort does not match Vite dev port $devPort." }
  if ($basePath -and $pwPath -ne $basePath) { Add-Failure "Playwright base path '$pwPath' does not match configured base '$basePath'." }
} else { Add-Failure 'Could not read Playwright web server URL from playwright.config.ts.' }

if ($basePath) {
  $endpointDocs = @(
    'README.md',
    'INSTALL.md',
    '.agents/skills/project-maintenance/SKILL.md',
    '.agents/skills/browser-testing/SKILL.md',
    '.opencode/agents/test-specialist.md',
    '.codex/agents/test-specialist.toml'
  )
  foreach ($doc in $endpointDocs) {
    $text = & $readText $doc
    if (-not $text) { continue }
    if ($text -match 'localhost:5173') {
      Add-Warning "$doc uses localhost:5173; Vite binds 127.0.0.1, so prefer 127.0.0.1:5173."
    }
    if ($text -match '127\.0\.0\.1:5173' -and $text -notmatch [regex]::Escape($basePath) -and $text -notmatch '<base>') {
      Add-Warning "$doc references 127.0.0.1:5173 without the configured base path $basePath."
    }
  }
}

if ($CheckOutdated) {
  Write-Section 'npm outdated (informational)'
  try {
    & npm outdated
    if ($LASTEXITCODE -ne 0) { Write-Host "npm outdated reported updates (exit $LASTEXITCODE)." -ForegroundColor Yellow }
  } catch {
    Add-Warning "Failed to run npm outdated: $($_.Exception.Message)"
  }
}

if ($CheckAudit) {
  Write-Section 'npm audit (informational)'
  try {
    & npm audit --audit-level=moderate
    if ($LASTEXITCODE -ne 0) { Add-Warning "npm audit reported issues (exit $LASTEXITCODE)." }
  } catch {
    Add-Warning "Failed to run npm audit: $($_.Exception.Message)"
  }
}

if ($ApplyPackageUpdates) {
  Write-Section 'npm update (explicit opt-in)'
  Write-Host 'Applying npm update (respects semver ranges in package.json)...'
  try {
    & npm update
    if ($LASTEXITCODE -ne 0) { Add-Failure "npm update failed (exit $LASTEXITCODE)." }
    else { Add-Ok 'npm update completed. Review package-lock.json and run required checks for app-code changes.' }
  } catch {
    Add-Failure "Failed to run npm update: $($_.Exception.Message)"
  }
}

Write-Section 'Summary'
Write-Host ("Failures: {0}" -f $failures.Count)
Write-Host ("Warnings: {0}" -f $warnings.Count)
if ($failures.Count -gt 0) {
  Write-Host 'Maintenance check failed.' -ForegroundColor Red
  exit 1
}
Write-Host 'Maintenance check passed.' -ForegroundColor Green
exit 0
