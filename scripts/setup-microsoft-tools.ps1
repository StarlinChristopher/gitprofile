#requires -Version 5.1
<#
.SYNOPSIS
    Configures all Microsoft development tools for the gitprofile project.

.DESCRIPTION
    Sets up environment variables, NuGet sources, MSBuild paths, PowerShell
    profile, and .NET SDK configuration for:
      * .NET SDK 8.0.428 (D:\dotnet)
      * .NET Runtime 10.0.16 (C:\Program Files\dotnet)
      * MSBuild 17.x (Visual Studio 2022 BuildTools)
      * PowerShell 5.1
      * winget
      * Docker Desktop

    All tooling is redirected to D: where possible (C: was full).

.PARAMETER ApplyUserEnv
    If set, writes environment variables to the Windows user environment
    (persistent across reboots).

.PARAMETER SkipPath
    If set, skips modifying the system PATH.

.EXAMPLE
    .\scripts\setup-microsoft-tools.ps1 -ApplyUserEnv

.EXAMPLE
    .\scripts\setup-microsoft-tools.ps1
#>
[CmdletBinding()]
param(
    [switch]$ApplyUserEnv,
    [switch]$SkipPath
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

#region Tool Paths

$DOTNET_SDK_DIR   = "D:\dotnet"
$DOTNET_RUNTIME   = "C:\Program Files\dotnet"
$MSBUILD_DIR      = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\amd64"
$VS_BUILDTOOLS    = "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools"
$POWERSHELL_51    = "C:\WINDOWS\System32\WindowsPowerShell\v1.0"
$WINGET_DIR       = "C:\Users\Lenovo\AppData\Local\Microsoft\WindowsApps"
$NUGET_CACHE      = "D:\nuget-cache"
$DOTNET_CLI_HOME  = "D:\dotnet-cli"

#endregion

#region 1. Create Required Directories

$dirs = @(
    $NUGET_CACHE,
    $DOTNET_CLI_HOME,
    Join-Path $env:USERPROFILE "Source\repos\gitprofile\logs"
)
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Write-Host "Created: $d"
    }
}

#endregion

#region 2. Environment Variables (Session)

$env:DOTNET_ROOT        = $DOTNET_SDK_DIR
$env:DOTNET_CLI_HOME    = $DOTNET_CLI_HOME
$env:NUGET_PACKAGES     = $NUGET_CACHE
$env:MSBUILD_EXE_PATH   = Join-Path $MSBUILD_DIR "MSBuild.exe"
$env:VS170COMNTOOLS     = $VS_BUILDTOOLS
$env:DOTNET_ROLL_FORWARD = "Major"

# Prepend D:\dotnet to PATH so the SDK we installed takes precedence
$newPath = "$DOTNET_SDK_DIR;" + $env:PATH
if (-not $SkipPath) {
    $env:PATH = $newPath
}

Write-Host "=== Session environment configured ==="
Write-Host "DOTNET_ROOT       = $env:DOTNET_ROOT"
Write-Host "DOTNET_CLI_HOME   = $env:DOTNET_CLI_HOME"
Write-Host "NUGET_PACKAGES    = $env:NUGET_PACKAGES"
Write-Host "MSBUILD_EXE_PATH  = $env:MSBUILD_EXE_PATH"
Write-Host "PATH (first 200)  = $($env:PATH.Substring(0, [math]::Min(200, $env:PATH.Length)))"

#endregion

#region 3. Persistent User Environment (Optional)

if ($ApplyUserEnv) {
    [Environment]::SetEnvironmentVariable("DOTNET_ROOT", $DOTNET_SDK_DIR, "User")
    [Environment]::SetEnvironmentVariable("DOTNET_CLI_HOME", $DOTNET_CLI_HOME, "User")
    [Environment]::SetEnvironmentVariable("NUGET_PACKAGES", $NUGET_CACHE, "User")
    [Environment]::SetEnvironmentVariable("MSBUILD_EXE_PATH", $env:MSBUILD_EXE_PATH, "User")
    [Environment]::SetEnvironmentVariable("VS170COMNTOOLS", $VS_BUILDTOOLS, "User")
    [Environment]::SetEnvironmentVariable("DOTNET_ROLL_FORWARD", "Major", "User")

    # Persist PATH (append D:\dotnet if not already present)
    $currentUserPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($currentUserPath -notlike "*D:\dotnet*") {
        [Environment]::SetEnvironmentVariable("Path", "$DOTNET_SDK_DIR;$currentUserPath", "User")
    }

    Write-Host "Persistent user environment variables written."
}

#endregion

#region 4. Verify Microsoft Tools

Write-Host ""
Write-Host "=== Microsoft Tools Verification ==="

$tools = @{
    ".NET SDK"      = @("D:\dotnet\dotnet.exe", "--version")
    "MSBuild"       = @(Join-Path $MSBUILD_DIR "MSBuild.exe", "/version")
    "PowerShell 5.1"= @(Join-Path $POWERSHELL_51 "powershell.exe", "-Command", "`$PSVersionTable.PSVersion")
    "winget"        = @("winget.exe", "--version")
    "Docker"        = @("docker.exe", "--version")
}

foreach ($name in $tools.Keys) {
    $cmd = $tools[$name]
    try {
        $result = & $cmd[0] @($cmd[1..$cmd.Length]) 2>&1 | Select-Object -First 1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "  [OK]  $name : $result"
        } else {
            Write-Host "  [WARN] $name : exited $LASTEXITCODE"
        }
    } catch {
        Write-Host "  [FAIL] $name : $_"
    }
}

#endregion

#region 5. Print .NET SDK info

Write-Host ""
& D:\dotnet\dotnet.exe --list-sdks 2>&1
Write-Host ""
& D:\dotnet\dotnet.exe --list-runtimes 2>&1

#endregion

Write-Host ""
Write-Host "Microsoft tools configuration complete."
exit 0
