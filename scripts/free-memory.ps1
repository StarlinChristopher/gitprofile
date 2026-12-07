[CmdletBinding(SupportsShouldProcess = $true)]
param(
  [switch]$CloseTestProcesses,
  [switch]$CloseBrowsers,
  [switch]$CloseVSCode,
  [switch]$CloseIntelliJ,
  [switch]$ListOnly
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd([System.IO.Path]::DirectorySeparatorChar)

function Get-MemorySnapshot {
  $os = Get-CimInstance Win32_OperatingSystem
  [pscustomobject]@{
    FreeGB = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    TotalGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
  }
}

Write-Host 'Largest processes by working set:'
Get-Process -ErrorAction SilentlyContinue |
  Sort-Object WorkingSet64 -Descending |
  Select-Object -First 20 Id, ProcessName, @{Name='WorkingSetMB';Expression={[math]::Round($_.WorkingSet64 / 1MB, 1)}} |
  Format-Table -AutoSize

$processes = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue
$targets = foreach ($process in $processes) {
  $line = [string]$process.CommandLine
  $name = [string]$process.Name
  $repoOwned = $line -and
    $line.IndexOf($repoRoot, [System.StringComparison]::OrdinalIgnoreCase) -ge 0
  $testRunner = $repoOwned -and
    $name -match '^(node|npm|playwright)(\.exe)?$' -and
    $line -match '(?i)playwright|test:e2e|vite.*test'
  $browser = $CloseBrowsers -and $name -match '^(chrome|msedge|firefox)(\.exe)?$'
  $vscode = $CloseVSCode -and $name -eq 'Code.exe'
  $intellij = $CloseIntelliJ -and $name -match '^(idea64|idea)(\.exe)?$'
  if ($testRunner -or $repoTestNode -or $browser -or $vscode -or $intellij) {
    [pscustomobject]@{ ProcessId=[int]$process.ProcessId; Name=$name; CommandLine=$line; IsTest=($testRunner -or $repoTestNode) }
  }
}

if (-not $CloseTestProcesses) {
  $targets = $targets | Where-Object { -not $_.IsTest }
} else {
  $targets = $targets | Where-Object { $_.IsTest -or $CloseBrowsers -or $CloseVSCode -or $CloseIntelliJ }
}

if ($ListOnly) {
  Write-Host 'Processes selected by the requested switches (no processes will be stopped):'
  $targets | Select-Object ProcessId, Name, CommandLine | Format-List
  return
}

foreach ($target in $targets) {
  $process = Get-Process -Id $target.ProcessId -ErrorAction SilentlyContinue
  if ($process -and $PSCmdlet.ShouldProcess("$($target.Name) PID $($target.ProcessId)", 'Stop selected process')) {
    Stop-Process -Id $target.ProcessId -Force -ErrorAction SilentlyContinue
    Write-Host "Stopped $($target.Name) PID $($target.ProcessId)."
  }
}

$snapshot = Get-MemorySnapshot
Write-Host ("Memory snapshot: {0:N2} GB free / {1:N2} GB total." -f $snapshot.FreeGB, $snapshot.TotalGB)
Write-Host 'Browsers and IDEs are left running unless their explicit switches are supplied.'
