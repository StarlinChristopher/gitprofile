[CmdletBinding()]
param(
  [ValidateSet('chromium', 'firefox', 'webkit', 'mobile-chromium', 'mobile-firefox', 'mobile-webkit')]
  [string]$Project = 'chromium',
  [switch]$AllProjects,
  [switch]$CleanArtifacts,
  [ValidateRange(512, 16384)]
  [int]$NodeHeapLimitMb = 2048
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$packageJson = Join-Path $repoRoot 'package.json'
if (-not (Test-Path -LiteralPath $packageJson -PathType Leaf)) {
  throw "package.json was not found at repository root: $repoRoot"
}

if ($CleanArtifacts) {
  $artifactPaths = @(
    'test-results',
    'playwright-report',
    'playwright/.cache',
    'node_modules/.vite'
  )

  foreach ($relativePath in $artifactPaths) {
    $target = [System.IO.Path]::GetFullPath((Join-Path $repoRoot $relativePath))
    if (-not $target.StartsWith($repoRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
      throw "Refusing to clean a path outside the repository: $target"
    }
    if (Test-Path -LiteralPath $target) {
      Remove-Item -LiteralPath $target -Recurse -Force
      Write-Host "Removed generated test/cache data: $relativePath"
    }
  }
}

$previousNodeOptions = $env:NODE_OPTIONS
$heapOption = "--max-old-space-size=$NodeHeapLimitMb"
$env:NODE_OPTIONS = if ([string]::IsNullOrWhiteSpace($previousNodeOptions)) {
  $heapOption
} else {
  "$previousNodeOptions $heapOption"
}

$arguments = @('run', 'test:e2e', '--', '--workers=1', '--reporter=line', '--trace=off')
if (-not $AllProjects) {
  $arguments += "--project=$Project"
}

Push-Location $repoRoot
try {
  Write-Host "Running Playwright with one worker and Node heap limit ${NodeHeapLimitMb}MB."
  if ($AllProjects) {
    Write-Host 'Selected projects: all configured browsers and device profiles (serialized).'
  } else {
    Write-Host "Selected project: $Project"
  }
  & npm.cmd @arguments
  exit $LASTEXITCODE
} finally {
  Pop-Location
  $env:NODE_OPTIONS = $previousNodeOptions
}
