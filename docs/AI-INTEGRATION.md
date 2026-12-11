# AI Integration — Google, ChatGPT, Claude (scoped to gitprofile only)

This document describes how to connect Google (Gemini), OpenAI (ChatGPT), and
Anthropic (Claude) to your local gitprofile agent so they have **full access
only to `C:\Users\Lenovo\Source\repos\gitprofile`**, authenticated with the
local self-signed certificate created by `scripts/create-local-cert.ps1`.

## Security model

| Boundary | How it's enforced |
|----------|-------------------|
| **Folder scope** | The local agent only ever serves files under `RepoRoot`. Every file path is canonicalized and rejected if it escapes the repo (no `..` traversal, no drive letters outside `C:\Users\Lenovo\Source\repos\gitprofile`). |
| **Network scope** | The Kestrel HTTPS server binds to `127.0.0.1` only (localhost). It is not reachable from your LAN or the internet. |
| **Auth scope** | Client-certificate mutual TLS. Only callers presenting `gitprofile-local-agent.pfx` (from `.local-cert/`) can call the local endpoints. |
| **Credentials** | Google/OpenAI/Anthropic API keys live in **ignored** `.env` — never committed, never in Docker images. |

## 1. Create the local certificate (one time)

```powershell
# From the repo root:
.\scripts\create-local-cert.ps1
```

You'll be prompted for a PFX password. This produces:

- `.local-cert/gitprofile-local-agent.cer` — public cert (safe to give to local AI tooling)
- `.local-cert/gitprofile-local-agent.pfx` — private + public key (keep secret)

The cert is installed into `Cert:\CurrentUser\Root` and is valid for `127.0.0.1` / `localhost` only.

## 2. Store AI API keys (ignored by git)

Create `.env` in the repo root (it is gitignored):

```ini
# GitHub (already used by the existing API proxy)
GITHUB_TOKEN=ghp_...

# AI providers — set only the ones you want
GOOGLE_API_KEY=AIza...           # Gemini / Google
OPENAI_API_KEY=sk-...           # ChatGPT
ANTHROPIC_API_KEY=sk-ant-...    # Claude
```

Never commit `.env`. `.gitignore` already excludes it.

## 3. Run the local agent

Install the .NET SDK (matching `TargetFramework net8.0` in
`src/dotnet-local-agent/GitProfile.LocalAgent.csproj`), then:

```powershell
$env:ASPNETCORE_Kestrel__Certificates__Default__Path = "C:\Users\Lenovo\Source\repos\gitprofile\.local-cert\gitprofile-local-agent.pfx"
$env:ASPNETCORE_Kestrel__Certificates__Default__Password = "<your-pfx-password>"
dotnet run --project src/dotnet-local-agent -- serve
```

The agent exposes `https://127.0.0.1:54321` (localhost only, client cert required):

| Endpoint | Method | Scope |
|----------|--------|-------|
| `/api/tech-stack` | GET | Reads `tech-stack.manifest.json` (gitprofile only) |
| `/api/files/{*path}` | GET | Read a file under the repo root only |
| `/api/sync` | POST | Commit + push manifest to GitHub (origin/main) |

## 4. Connect Google / ChatGPT / Claude

Each provider calls your **local agent** over HTTPS with the client cert, OR your agent calls the provider on your behalf, passing only gitprofile-scoped context. Below is a minimal, provider-agnostic C# pattern (add to `Program.cs` or a new `AiGateway.cs`).

> ⚠️ You must supply your own API keys. This repo does not include any provider credentials.

```csharp
using System.Net.Http;
using System.Security.Cryptography.X509Certificates;

public sealed class ScopedAiGateway
{
    private readonly HttpClient _http;
    private readonly string _repoRoot = @"C:\Users\Lenovo\Source\repos\gitprofile";

    public ScopedAiGateway(string apiKey, string provider)
    {
        // Client cert for mutual TLS to your LOCAL agent (localhost only).
        var cert = new X509Certificate2(
            Path.Combine(_repoRoot, ".local-cert", "gitprofile-local-agent.pfx"),
            "<your-pfx-password>");
        var handler = new HttpClientHandler { ClientCertificates = { cert } };
        _http = new HttpClient(handler);
        _http.DefaultRequestHeaders.Add("X-GitProfile-Scope", _repoRoot);

        // Provider API key (Google / OpenAI / Anthropic) — from .env, never hard-coded.
        _http.DefaultRequestHeaders.Add("Authorization", $"Bearer {apiKey}");
    }

    // Call the provider API with context limited to gitprofile.
    public async Task<string> AskAsync(string prompt)
    {
        var scopedPrompt = $"[Scope: gitprofile repo only] {prompt}";
        var body = new { model = "gpt-4o-mini", messages = new[] { new { role = "user", content = scopedPrompt } } };
        var resp = await _http.PostAsJsonAsync("https://api.openai.com/v1/chat/completions", body);
        resp.EnsureSuccessStatusCode();
        return await resp.Content.ReadAsStringAsync();
    }
}
```

**Important scoping rule:** when you send repo content to any AI provider, read it through the local agent's `/api/files/{*path}` endpoint first (which enforces the repo-root boundary), then forward only that content. Never let the AI provider enumerate your filesystem directly.

## 5. Example: ask Claude about your tech stack (PowerShell)

```powershell
$cert = Join-Path $PSScriptRoot "..\.local-cert\gitprofile-local-agent.pfx"
$manifest = Get-Content tech-stack.manifest.json -Raw

$headers = @{
    "x-api-key" = $env:ANTHROPIC_API_KEY
    "anthropic-version" = "2023-06-01"
    "Content-Type" = "application/json"
}

$body = @{
    model = "claude-3-haiku-20240307"
    max_tokens = 500
    messages = @(
        @{
            role = "user"
            content = "You may only read files in C:\Users\Lenovo\Source\repos\gitprofile. Summarize this tech stack: $manifest"
        }
    )
} | ConvertTo-Json -Depth 5

Invoke-RestMethod -Uri "https://api.anthropic.com/v1/messages" -Method Post -Headers $headers -Body $body
```

Replace `api.anthropic.com` with `generativelanguage.googleapis.com` (Google) or `api.openai.com` (ChatGPT) and their respective auth headers/body shapes.

## 6. What "full access only to gitprofile" means in code

The .NET agent rejects any path that doesn't canonicalize under `RepoRoot`:

```csharp
public bool IsScoped(string requestedPath)
{
    var full = Path.GetFullPath(requestedPath);
    var root = Path.GetFullPath(_repoRoot) + Path.DirectorySeparatorChar;
    return full.StartsWith(root, StringComparison.OrdinalIgnoreCase);
}
```

If `IsScoped` returns false, the request is rejected with 403. This guarantees
Google, ChatGPT, and Claude can never read or write outside your gitprofile
folder, even if their prompts are manipulated.

## 7. Sync cadence

After the AI tools help you edit files in the repo, re-scan and push:

```powershell
.\scripts\detect-windows-tools.ps1
.\scripts\sync-gitprofile.ps1
```

This keeps `tech-stack.manifest.json` and your GitHub profile in sync with the
local machine.
