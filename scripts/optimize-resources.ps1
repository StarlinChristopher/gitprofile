[CmdletBinding(SupportsShouldProcess = $true)]
param(
  [switch]$CleanProjectArtifacts,
  [switch]$CleanUserTemp,
  [switch]$StopRepoProcesses,
  [Alias('StopAllBrowserProcesses')]
  [switch]$StopRepoBrowserProcesses,
  [switch]$CleanNpmCache,
  [ValidateRange(1, 720)]
  [int]$TempMaxAgeHours = 72
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd([System.IO.Path]::DirectorySeparatorChar)
$cutoff = (Get-Date).AddHours(-$TempMaxAgeHours)

if ($StopRepoProcesses) {
  $processes = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue
  $targets = $processes | Where-Object {
    $line = [string]$_.CommandLine
    $repoOwned = $line -and
      $line.IndexOf($repoRoot, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
    $repoOwnedNode = $repoOwned -and $_.Name -match '^node(\.exe)?$' -and
      $line -match '(?i)vite|playwright|tsx|concurrently|npm'
    $repoBrowser = $_.Name -match '^(chrome|msedge|firefox|webkit|MiniBrowser)(\.exe)?$' -and
      $line -and $line.IndexOf($repoRoot, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -and
      $line -match '(?i)playwright|ms-playwright'
    $repoOwnedNode -or $repoBrowser
  }
  foreach ($process in $targets) {
    if ($PSCmdlet.ShouldProcess("$($process.Name) PID $($process.ProcessId)", 'Stop repo-owned Node or Playwright browser process')) {
      Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue
      Write-Host "Stopped repo/test process PID $($process.ProcessId) ($($process.Name))."
    }
  }
}

if ($StopRepoBrowserProcesses) {
  $browserProcesses = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -match '^(chrome|msedge|firefox)(\.exe)?$' -and $_.CommandLine -and
      $_.CommandLine.IndexOf($repoRoot, [System.StringComparison]::OrdinalIgnoreCase) -ge 0 -and
      $_.CommandLine -match '(?i)playwright|ms-playwright'
  }
  foreach ($process in $browserProcesses) {
    if ($PSCmdlet.ShouldProcess("$($process.Name) PID $($process.ProcessId)", 'Close this repository Playwright browser process')) {
      Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue
      Write-Host "Closed repo Playwright browser process $($process.Name) PID $($process.ProcessId)."
    }
  }
}

if ($CleanNpmCache) {
  $npmCachePath = (& npm.cmd config get cache).Trim()
  if ([string]::IsNullOrWhiteSpace($npmCachePath) -or -not (Test-Path -LiteralPath $npmCachePath -PathType Container)) {
    throw "Could not resolve the npm cache directory safely: $npmCachePath"
  }
  if ($PSCmdlet.ShouldProcess($npmCachePath, 'Clear npm download cache (dependencies can be fetched again)')) {
    & npm.cmd cache clean --force
    if ($LASTEXITCODE -ne 0) { throw "npm cache clean exited with code $LASTEXITCODE" }
  }
}

if ($CleanProjectArtifacts) {
  $artifactPaths = @('test-results', 'playwright-report', 'playwright/.cache', 'node_modules/.vite')
  foreach ($relativePath in $artifactPaths) {
    $target = [System.IO.Path]::GetFullPath((Join-Path $repoRoot $relativePath))
    if (-not $target.StartsWith($repoRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
      throw "Refusing to clean a path outside the repository: $target"
    }
    if (Test-Path -LiteralPath $target) {
      if ($PSCmdlet.ShouldProcess($target, 'Remove generated test/cache artifacts')) {
        Remove-Item -LiteralPath $target -Recurse -Force
        Write-Host "Removed generated artifacts: $relativePath"
      }
    }
  }
}

if ($CleanUserTemp) {
  $tempRoot = [System.IO.Path]::GetFullPath($env:TEMP).TrimEnd([System.IO.Path]::DirectorySeparatorChar)
  if (-not (Test-Path -LiteralPath $tempRoot -PathType Container)) {
    throw "User temp directory does not exist: $tempRoot"
  }
  Get-ChildItem -LiteralPath $tempRoot -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -lt $cutoff -and $_.Name -notmatch '^playwright_' } |
    ForEach-Object {
      if ($PSCmdlet.ShouldProcess($_.FullName, "Remove user temp item older than $TempMaxAgeHours hours")) {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Removed aged temp item: $($_.Name)"
      }
    }
}

$os = Get-CimInstance Win32_OperatingSystem
Write-Host ("Resource snapshot: free RAM {0:N2} GB / {1:N2} GB; temp cutoff {2:yyyy-MM-dd HH:mm}" -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB), $cutoff)
Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' |
  Select-Object DeviceID, @{Name='FreeGB';Expression={[math]::Round($_.FreeSpace / 1GB, 2)}}, @{Name='SizeGB';Expression={[math]::Round($_.Size / 1GB, 2)}} |
  Format-Table -AutoSize
Write-Host 'No system services, unrelated IDEs/browsers, package caches, or user files are modified unless explicitly selected above.'
