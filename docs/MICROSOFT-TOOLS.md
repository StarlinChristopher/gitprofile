# Microsoft Tools Configuration — gitprofile

All Microsoft development tools are configured for the gitprofile project.
Because the **C: drive was full (0 bytes free)**, all tooling has been
redirected to **D:** where possible.

---

## Installed Microsoft Tools

| Tool | Version | Location | Status |
|------|---------|----------|--------|
| .NET SDK | 8.0.428 | `D:\dotnet` | ✅ Installed |
| .NET Runtime | 10.0.16 | `C:\Program Files\dotnet\shared` | ✅ Installed |
| MSBuild | 17.x | `C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\amd64\MSBuild.exe` | ✅ Installed |
| Visual Studio BuildTools | 2022 | `C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools` | ✅ Installed |
| PowerShell | 5.1 | `C:\WINDOWS\System32\WindowsPowerShell\v1.0\powershell.exe` | ✅ Installed |
| PowerShell | 7.x | `pwsh` (not on PATH) | ⚠️ Not installed |
| winget | — | `C:\Users\Lenovo\AppData\Local\Microsoft\WindowsApps\winget.exe` | ✅ Installed |
| NuGet | — | `D:\nuget-cache` (cache only) | ✅ Configured |
| Docker Desktop | — | `C:\Users\Lenovo\AppData\Local\Programs\DockerDesktop` | ✅ Installed |

---

## Drive Redirection Summary

| Item | Default Location | Actual Location | Reason |
|------|-----------------|-----------------|--------|
| .NET SDK | `C:\Program Files\dotnet\sdk` | `D:\dotnet` | C: full |
| NuGet cache | `%USERPROFILE%\.nuget\packages` | `D:\nuget-cache\packages` | C: full |
| .NET CLI home | `%USERPROFILE%` | `D:\dotnet-cli` | C: full |
| npm cache | `%APPDATA%\npm-cache` | `D:\npm-cache` | C: full |
| .NET temp | `%TEMP%` | `D:\temp` | C: full |

---

## Quick Setup Scripts

### PowerShell (recommended)
```powershell
# Run once to configure session environment
.\scripts\setup-microsoft-tools.ps1

# Run with -ApplyUserEnv to persist across reboots
.\scripts\setup-microsoft-tools.ps1 -ApplyUserEnv
```

### Batch/CMD
```cmd
.\scripts\setup-microsoft-tools.bat
```

### PowerShell Profile (auto-loaded)
The profile at `C:\Users\Lenovo\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1`
configures the environment on every PowerShell launch and adds helper functions:

| Function | Description |
|----------|-------------|
| `dotnet-version` | Show .NET SDK version |
| `dotnet-sdks` | List installed .NET SDKs |
| `dotnet-runtimes` | List installed .NET runtimes |
| `msbuild-version` | Show MSBuild version |
| `gp-scan` | Scan gitprofile tech stack |
| `gp-sync` | Scan + sync manifest to GitHub |

---

## Environment Variables

| Variable | Value | Purpose |
|----------|-------|---------|
| `DOTNET_ROOT` | `D:\dotnet` | .NET SDK root |
| `DOTNET_CLI_HOME` | `D:\dotnet-cli` | .NET CLI home directory |
| `NUGET_PACKAGES` | `D:\nuget-cache` | NuGet global packages folder |
| `MSBUILD_EXE_PATH` | `...\MSBuild.exe` | MSBuild executable path |
| `VS170COMNTOOLS` | `...\BuildTools` | Visual Studio 2022 tools path |
| `DOTNET_ROLL_FORWARD` | `Major` | .NET roll-forward policy |
| `PATH` | `D:\dotnet;` + existing | SDK takes precedence |

---

## NuGet Configuration

File: `D:\nuget-cache\NuGet.Config`

- **Package source:** `https://api.nuget.org/v3/index.json`
- **Global packages folder:** `D:\nuget-cache\packages`
- **VS offline packages:** Included as secondary source

---

## .NET Agent Configuration

File: `src/dotnet-local-agent/appsettings.json`

The `MicrosoftTools` section documents all Microsoft tool paths used by the
agent. The agent builds and publishes successfully to `D:\GitProfileAgent\publish\`.

---

## Verification Commands

```powershell
# .NET SDK
D:\dotnet\dotnet.exe --version
D:\dotnet\dotnet.exe --list-sdks
D:\dotnet\dotnet.exe --list-runtimes

# MSBuild
"C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\amd64\MSBuild.exe" /version

# winget
winget --version

# Docker
docker --version

# PowerShell 5.1
powershell -Command "$PSVersionTable.PSVersion"
```

---

## Notes

- The .NET agent compiles and publishes successfully but **cannot execute** on this machine due to Windows AppLocker blocking unsigned assemblies. To run it, sign the assembly or add an AppLocker exception (requires admin rights).
- All PowerShell scripts work without the .NET SDK and are the recommended lightweight path.
- C: drive recovered from 0 bytes → 12.25 GB free (10.4%) after cleanup.
