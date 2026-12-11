#requires -Version 5.1
<#
.SYNOPSIS
    Lightweight tech-stack scanner for the gitprofile repo.
    Detects installed .NET / Windows / Node / Docker tools and writes
    tech-stack.manifest.json (read-only — never modifies the repo).

.DESCRIPTION
    This is the PowerShell equivalent of src/dotnet-local-agent. It runs with
    Windows PowerShell 5.1 (no .NET SDK required) and scopes ALL activity to
    C:\Users\Lenovo\Source\repos\gitprofile.

.PARAMETER RepoRoot
    Path to the gitprofile repository. Defaults to the %USERPROFILE%\Source\repos\gitprofile.

.PARAMETER OutPath
    Destination manifest path. Defaults to <RepoRoot>/tech-stack.manifest.json.

.EXAMPLE
    .\scripts\detect-windows-tools.ps1

.EXAMPLE
    .\scripts\detect-windows-tools.ps1 -RepoRoot C:\Users\Lenovo\Source\repos\gitprofile -OutPath tech-stack.manifest.json
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = (Join-Path $env:USERPROFILE "Source\repos\gitprofile"),
    [string]$OutPath  = ""
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not (Test-Path $RepoRoot -PathType Container)) {
    Write-Error "Repo root not found: $RepoRoot"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($OutPath)) {
    $OutPath = Join-Path $RepoRoot "tech-stack.manifest.json"
}

#region Helpers

function Add-Tool {
    param([string]$Name, [string]$Category, [string]$EvidenceFile, [bool]$Lightweight = $true, [string]$Version = $null)
    $script:Tools += [pscustomobject]@{
        Name          = $Name
        Category      = $Category
        EvidenceFile  = $EvidenceFile
        Version       = $Version
        Lightweight   = $Lightweight
        DetectedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
    }
}

function Test-Command {
    param([string]$Name)
    return (Get-Command $Name -ErrorAction SilentlyContinue) -ne $null
}

# Runs a native tool and returns its stdout, never throwing.
function Get-ToolVersion {
    param([string[]]$Command)
    try {
        $p = Start-Process -FilePath $Command[0] -ArgumentList ($Command[1..$Command.Length] -join ' ') -NoNewWindow -PassThru -RedirectStandardOutput "$env:TEMP\gp-out.tmp" -RedirectStandardError "$env:TEMP\gp-err.tmp" -ErrorAction SilentlyContinue
        if ($p) { $p.WaitForExit() }
        $out = Get-Content "$env:TEMP\gp-out.tmp" -Raw -ErrorAction SilentlyContinue
        Remove-Item "$env:TEMP\gp-out.tmp" -ErrorAction SilentlyContinue
        Remove-Item "$env:TEMP\gp-err.tmp" -ErrorAction SilentlyContinue
        return ($out -join ' ').Trim()
    } catch {
        return $null
    }
}

function Get-RegValue {
    param([string]$Path, [string]$Name)
    try {
        return (Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue).$Name
    } catch {
        return $null
    }
}

function Convert-RelativePath {
    param([string]$FullPath)
    $root = $RepoRoot.TrimEnd('\')
    if ($FullPath -eq $root) { return '.' }
    if ($FullPath.StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        return $FullPath.Substring($root.Length + 1) -replace '\\', '/'
    }
    return $FullPath -replace '\\', '/'
}

function Is-IgnoredPath {
    param([string]$RelativePath)
    $ignored = @(
        'node_modules/', '.git/', 'dist/', 'build/', 'out/', 'bin/', 'obj/',
        'test-results/', '.venv/', '.next/', '.cache/', 'coverage/', 'playwright-report/'
    )
    foreach ($p in $ignored) {
        if ($RelativePath.StartsWith($p, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $RelativePath -like '*/.git/*'
}

#endregion

$Tools = [System.Collections.Generic.List[pscustomobject]]::new()

# --- 1. .NET / Windows tools ------------------------------------------------
$dotnetExe = Get-Command dotnet -ErrorAction SilentlyContinue
if ($dotnetExe) {
    $dotnetVer = Get-ToolVersion @("dotnet", "--version")
    Add-Tool -Name ".NET Runtime/SDK" -Category ".NET" -EvidenceFile "dotnet.exe" -Version $dotnetVer -Lightweight $true
}

$vsBuildTools = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\2022\BuildTools"
if (Test-Path $vsBuildTools) {
    Add-Tool -Name "Visual Studio 2022 BuildTools" -Category "Windows /.NET" -EvidenceFile $vsBuildTools -Lightweight $false
}

$msbuild = Join-Path $vsBuildTools "MSBuild\Current\Bin\msbuild.exe"
if (Test-Path $msbuild) {
    Add-Tool -Name "MSBuild" -Category ".NET" -EvidenceFile (Convert-RelativePath $msbuild) -Lightweight $true
}

$nugetExe = Get-Command nuget -ErrorAction SilentlyContinue
if ($nugetExe) {
    Add-Tool -Name "NuGet" -Category ".NET" -EvidenceFile (Get-Command nuget).Source -Lightweight $true
}

if (Test-Command git) {
    $gitVer = Get-ToolVersion @("git", "--version")
    Add-Tool -Name "Git" -Category "Windows" -EvidenceFile "git.exe" -Version $gitVer -Lightweight $true
}

if (Test-Command node) {
    Add-Tool -Name "Node.js" -Category "JavaScript" -EvidenceFile "node.exe" -Version (Get-ToolVersion @("node", "--version")) -Lightweight $true
}
if (Test-Command npm) {
    Add-Tool -Name "npm" -Category "JavaScript" -EvidenceFile "npm.cmd" -Version (Get-ToolVersion @("npm", "--version")) -Lightweight $true
}

if (Test-Command docker) {
    Add-Tool -Name "Docker" -Category "Containers" -EvidenceFile "docker.exe" -Lightweight $false
}

if (Test-Command winget) {
    Add-Tool -Name "winget" -Category "Windows" -EvidenceFile "winget.exe" -Lightweight $true
}

if (Test-Command pwsh) {
    Add-Tool -Name "PowerShell 7 (pwsh)" -Category "Windows" -EvidenceFile "pwsh.exe" -Version (Get-ToolVersion @("pwsh", "--version")) -Lightweight $true
}
elseif (Test-Command powershell) {
    Add-Tool -Name "Windows PowerShell 5.1" -Category "Windows" -EvidenceFile "powershell.exe" -Version ((Get-Command powershell).Version.ToString()) -Lightweight $true
}

# --- 2. Package.json dependencies -------------------------------------------
$pkgJson = Join-Path $RepoRoot "package.json"
if (Test-Path $pkgJson) {
    $pkg = Get-Content $pkgJson -Raw | ConvertFrom-Json -ErrorAction SilentlyContinue
    if ($pkg) {
        foreach ($section in @("dependencies", "devDependencies")) {
            if ($null -eq $pkg.$section) { continue }
            $props = $pkg.$section.PSObject.Properties
            foreach ($prop in $props) {
                $name = $prop.Name
                $ver  = $prop.Value
                $cat = switch -regex ($name) {
                    { $_ -match "react|vite|tailwind|daisyui|three|shader|liquid-glass" } { "Web" }
                    { $_ -match "playwright|vitest|eslint|prettier|commitlint|husky" } { "Tooling" }
                    { $_ -match "express|tsx|axios" } { "Server" }
                    default { "JavaScript" }
                }
                $light = -not ($name -match "three|@react-three|liquid-glass|shadergradient")
                Add-Tool -Name $name -Category $cat -EvidenceFile "package.json" -Version $ver -Lightweight $light
            }
        }
    }
}

# --- 3. gitprofile.config.ts declared skills --------------------------------
$configTs = Join-Path $RepoRoot "gitprofile.config.ts"
if (Test-Path $configTs) {
    $text = Get-Content $configTs -Raw
    $knownNet = @(".NET","ASP.NET Core","WPF","WinForms","MAUI","Blazor","Entity Framework","MSBuild","NuGet","Visual Studio","VSIX","C#","F#","Visual Basic","PowerShell","winget")
    $knownWeb = @("React","TypeScript","JavaScript","Vite","Vue","Angular","Next.js","Tailwind CSS","daisyUI","Node.js","Express","Playwright","Vitest","Docker","Nginx","GitHub Actions","Git","GitHub")
    foreach ($skill in ($knownNet + $knownWeb)) {
        if ($text -contains $skill) {
            $cat = if ($knownNet -contains $skill) { ".NET / Windows" } else { "Web" }
            # avoid duplicates from package.json
            $exists = $Tools | Where-Object { $_.Name -eq $skill -and $_.Category -eq $cat }
            if (-not $exists) {
                Add-Tool -Name $skill -Category $cat -EvidenceFile "gitprofile.config.ts" -Lightweight $true
            }
        }
    }
}

# --- 4. Deduplicate & sort --------------------------------------------------
$dedup = $Tools | Group-Object { "$($_.Category)|$($_.Name)" } | ForEach-Object { $_.Group[0] } |
         Sort-Object Category, Name

$manifest = [pscustomobject]@{
    GeneratedAt = (Get-Date).ToUniversalTime().ToString("o")
    RepoRoot    = $RepoRoot
    ToolCount   = $dedup.Count
    Tools       = $dedup
}

$json = $manifest | ConvertTo-Json -Depth 10
$json | Set-Content -Path $OutPath -Encoding UTF8

Write-Host "Scanned $RepoRoot"
Write-Host "Tools detected: $($dedup.Count)"
Write-Host "Manifest written: $OutPath"
exit 0
