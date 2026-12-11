#requires -Version 5.1
<#
.SYNOPSIS
    Create a self-signed local certificate for scoped gitprofile access.

.DESCRIPTION
    Generates a self-signed certificate (CN=gitprofile-local-agent) bound to
    localhost, installs it into the CurrentUser\Root trust store, and exports
    both the CER (public) and PFX (private+public, password-protected) files
    into <RepoRoot>/.local-cert/.

    This cert is intended for:
      * The local .NET Kestrel server (src/dotnet-local-agent --serve)
      * Mutual-TLS auth so Google/ChatGPT/Claude integrations can prove they
        are talking only to your local gitprofile agent.

    The private key never leaves your machine. The cert scope is limited to
    127.0.0.1 / localhost — it is NOT valid for any public domain.

.PARAMETER RepoRoot
    Path to the gitprofile repository. Defaults to %USERPROFILE%\Source\repos\gitprofile.

.PARAMETER Password
    Password for the exported PFX private key. If omitted you will be prompted.

.PARAMETER Days
    Certificate validity in days. Default: 365.

.EXAMPLE
    .\scripts\create-local-cert.ps1 -Password "P@ssw0rd!"

.EXAMPLE
    .\scripts\create-local-cert.ps1   # prompts for PFX password
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = (Join-Path $env:USERPROFILE "Source\repos\gitprofile"),
    [string]$Password = "",
    [int]$Days        = 365
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not (Test-Path $RepoRoot -PathType Container)) {
    Write-Error "Repo root not found: $RepoRoot"
    exit 1
}

$certDir = Join-Path $RepoRoot ".local-cert"
if (-not (Test-Path $certDir)) { New-Item -ItemType Directory -Path $certDir | Out-Null }

# Prompt for PFX password if not supplied (securely, never echoed).
if ([string]::IsNullOrEmpty($Password)) {
    $pwd = Read-Host -AsSecureString "Enter PFX private-key password"
    $Password = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($pwd))
}

$subject = "CN=gitprofile-local-agent"
$notAfter = (Get-Date).AddDays($Days)

Write-Host "Creating self-signed cert: $subject (valid $Days days, localhost only) ..."

$cert = New-SelfSignedCertificate `
    -Subject $subject `
    -DnsName @("127.0.0.1","localhost") `
    -CertStoreLocation Cert:\CurrentUser\My `
    -KeyExportPolicy Exportable `
    -KeySpec KeyExchange `
    -KeyLength 2048 `
    -NotAfter $notAfter `
    -TextExtension @("2.5.29.19={text}ca=1") `
    -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.1") `
    -FriendlyName "gitprofile-local-agent"

# Trust it locally so clients (browsers / local AI tooling) accept it.
Copy-Item -Path $cert.PSPath -Destination "Cert:\CurrentUser\Root" -Force

$cerPath = Join-Path $certDir "gitprofile-local-agent.cer"
$pfxPath = Join-Path $certDir "gitprofile-local-agent.pfx"

# Export public cert (safe to share with local AI integrations).
$cert | Export-Certificate -Type CERT -Path $cerPath -Force

# Export private+public key (password protected — guard this file).
$certPwd = ConvertTo-SecureString -String $Password -Force -AsPlainText
$cert | Export-PfxCertificate -Path $pfxPath -Password $certPwd -Force

Write-Host "Certificate created and trusted in CurrentUser\Root."
Write-Host "Public cert (CER): $cerPath"
Write-Host "Private key (PFX): $pfxPath   <-- keep this file and its password secret"
Write-Host ""
Write-Host "To use with the .NET agent:"
Write-Host "  $env:ASPNETCORE_Kestrel__Certificates__Default__Path = $pfxPath"
Write-Host "  $env:ASPNETCORE_Kestrel__Certificates__Default__Password = <your password>"
exit 0
