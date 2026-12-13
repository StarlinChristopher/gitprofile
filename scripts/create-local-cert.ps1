#requires -Version 5.1
<#
.SYNOPSIS
    Create or renew the GitProfile localhost HTTPS certificate.

.DESCRIPTION
    Creates a server-authentication certificate for localhost and 127.0.0.1,
    trusts it in CurrentUser\Root, and exports private artifacts to the ignored
    .local-cert directory. The private key and generated password stay local.
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = (Join-Path $env:USERPROFILE "Source\repos\gitprofile"),
    [string]$Password = "",
    [int]$Days        = 365,
    [switch]$Ensure,
    [ValidateRange(1, 180)]
    [int]$RenewWithinDays = 30
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if (-not (Test-Path $RepoRoot -PathType Container)) {
    Write-Error "Repo root not found: $RepoRoot"
    exit 1
}

$certDir = Join-Path $RepoRoot ".local-cert"
if (-not (Test-Path $certDir)) { New-Item -ItemType Directory -Path $certDir | Out-Null }

# Restrict local key material and its password to the current Windows user.
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$icaclsPath = Join-Path $env:WINDIR "System32\icacls.exe"
& $icaclsPath $certDir /inheritance:r /grant:r "$($identity.Name):(OI)(CI)F" | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Error "Could not restrict the certificate directory to the current user."
    exit 1
}

# Use a random password by default and keep it beside the ignored PFX.
if ([string]::IsNullOrEmpty($Password)) {
    $randomBytes = New-Object byte[] 32
    $randomGenerator = [Security.Cryptography.RandomNumberGenerator]::Create()
    $randomGenerator.GetBytes($randomBytes)
    $Password = [Convert]::ToBase64String($randomBytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
    $randomGenerator.Dispose()
}

if ($Password -notmatch '^[\x21-\x7E]{20,}$') {
    Write-Error "PFX passwords must contain at least 20 non-space ASCII characters."
    exit 1
}

if ($Days -lt 30 -or $Days -gt 825) {
    Write-Error "Days must be between 30 and 825."
    exit 1
}

$subject = "CN=localhost"
$friendlyName = "GitProfile Local MCP HTTPS"
$notAfter = (Get-Date).AddDays($Days)
$pfxPath = Join-Path $certDir "gitprofile-localhost.pfx"
$cerPath = Join-Path $certDir "gitprofile-localhost.cer"
$pemPath = Join-Path $certDir "gitprofile-localhost.pem"
$passwordPath = Join-Path $certDir "gitprofile-localhost.password"

if ($Ensure) {
    $renewalThreshold = (Get-Date).AddDays($RenewWithinDays)
    $existingCertificate = Get-ChildItem Cert:\CurrentUser\My |
        Where-Object {
            $_.Subject -eq $subject -and
            $_.FriendlyName -eq $friendlyName -and
            $_.HasPrivateKey -and
            $_.NotAfter -gt $renewalThreshold
        } |
        Sort-Object NotAfter -Descending |
        Select-Object -First 1

    if ($existingCertificate) {
        $trustedCertificate = Get-ChildItem Cert:\CurrentUser\Root |
            Where-Object { $_.Thumbprint -eq $existingCertificate.Thumbprint } |
            Select-Object -First 1
        $artifactsExist = @($cerPath, $pemPath, $pfxPath, $passwordPath) |
            Where-Object { -not (Test-Path $_ -PathType Leaf) } |
            Measure-Object |
            Select-Object -ExpandProperty Count

        if ($trustedCertificate -and $artifactsExist -eq 0) {
            $exportedCertificate = [Security.Cryptography.X509Certificates.X509Certificate2]::new($cerPath)
            try {
                if ($exportedCertificate.Thumbprint -eq $existingCertificate.Thumbprint) {
                    $storedPassword = [IO.File]::ReadAllText($passwordPath)
                    $pemContents = [IO.File]::ReadAllText($pemPath)
                    $pfxHasContent = (Get-Item $pfxPath).Length -gt 0
                    if (
                        -not [string]::IsNullOrWhiteSpace($storedPassword) -and
                        $pfxHasContent -and
                        $pemContents.Contains("-----BEGIN CERTIFICATE-----")
                    ) {
                        Write-Host "Managed localhost certificate is current; no renewal needed."
                        Write-Host "Expires: $($existingCertificate.NotAfter.ToString('u'))"
                        exit 0
                    }
                }
            }
            finally {
                $exportedCertificate.Dispose()
            }
        }
    }
}

Write-Host "Creating self-signed localhost HTTPS certificate (valid $Days days) ..."

$cert = New-SelfSignedCertificate `
    -Subject $subject `
    -CertStoreLocation Cert:\CurrentUser\My `
    -KeyExportPolicy Exportable `
    -KeySpec KeyExchange `
    -KeyLength 3072 `
    -NotAfter $notAfter `
    -TextExtension @(
        "2.5.29.17={text}DNS=localhost&IPAddress=127.0.0.1",
        "2.5.29.19={text}ca=0",
        "2.5.29.37={text}1.3.6.1.5.5.7.3.1"
    ) `
    -FriendlyName $friendlyName

# Export before replacing existing trust so a failed export leaves the prior
# working certificate intact.
$certPwd = ConvertTo-SecureString -String $Password -Force -AsPlainText
$cert | Export-Certificate -Type CERT -FilePath $cerPath -Force | Out-Null
$cert | Export-PfxCertificate -FilePath $pfxPath -Password $certPwd -Force | Out-Null
$certificateBase64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($cerPath))
$pemLines = for ($offset = 0; $offset -lt $certificateBase64.Length; $offset += 64) {
    $length = [Math]::Min(64, $certificateBase64.Length - $offset)
    $certificateBase64.Substring($offset, $length)
}
$pem = "-----BEGIN CERTIFICATE-----`r`n$($pemLines -join "`r`n")`r`n-----END CERTIFICATE-----`r`n"
[IO.File]::WriteAllText($pemPath, $pem, [Text.Encoding]::ASCII)
[IO.File]::WriteAllText($passwordPath, $Password, [Text.Encoding]::ASCII)

# Trust the localhost-only server certificate for clients that use the Windows
# CurrentUser certificate store.
$rootStore = [Security.Cryptography.X509Certificates.X509Store]::new(
    [Security.Cryptography.X509Certificates.StoreName]::Root,
    [Security.Cryptography.X509Certificates.StoreLocation]::CurrentUser
)
$rootStore.Open([Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
try {
    $rootStore.Add($cert)
}
finally {
    $rootStore.Close()
}

# Remove only certificates created by this script and its legacy version.
foreach ($storeName in @("My", "Root")) {
    $store = [Security.Cryptography.X509Certificates.X509Store]::new(
        $storeName,
        [Security.Cryptography.X509Certificates.StoreLocation]::CurrentUser
    )
    $store.Open([Security.Cryptography.X509Certificates.OpenFlags]::ReadWrite)
    try {
        $oldCertificates = @(
            $store.Certificates |
                Where-Object {
                    $_.Thumbprint -ne $cert.Thumbprint -and (
                        $_.FriendlyName -eq $friendlyName -or
                        ($_.Subject -eq "CN=gitprofile-local-agent" -and $_.FriendlyName -eq "gitprofile-local-agent")
                    )
                }
        )
        foreach ($oldCertificate in $oldCertificates) {
            $store.Remove($oldCertificate)
        }
    }
    finally {
        $store.Close()
    }
}

Write-Host "Certificate installed in Cert:\CurrentUser\Root."
Write-Host "Thumbprint: $($cert.Thumbprint)"
Write-Host "Expires: $($cert.NotAfter.ToString('u'))"
Write-Host "Certificate files were written to the ignored .local-cert directory."
Write-Host "Restart the local MCP server after renewing this certificate."
exit 0
