# AGENTS.md

GitProfile is a React 19 + TypeScript portfolio built with Vite 8. It fetches GitHub profile/repo data at runtime. There is no application database.

## Essential commands

| Command                       | Purpose                                                         |
| ----------------------------- | --------------------------------------------------------------- |
| `npm run dev`                 | Start API proxy (:4174) + Vite (:5173) together                 |
| `npm run dev:api`             | Express API proxy alone (GitHub/Reddit/vLLM proxy)              |
| `npm run dev:gateway`         | Python FastAPI Zero Trust gateway alone (:8000)                 |
| `npm run dev:vite`            | Vite dev server alone                                           |
| `npm run dev:https`           | Vite dev server with HTTPS (mkcert localhost certs)             |
| `npm run build`               | `tsc` typecheck, then Vite production build to `dist/`          |
| `npm run test:unit`           | Vitest unit tests (`tests/*.unit.test.ts`)                      |
| `npm run test:e2e`            | Playwright E2E (6 projects, base URL `/gitprofile/`)            |
| `npm run lint`                | ESLint, zero warnings allowed                                   |
| `npm run prettier`            | Prettier check                                                  |
| `npm run session:init`        | Sync agent skills + validate MCP configs + sync manifest (run at session start) |
| `npm run agent:sync`          | Commit + push tech-stack.manifest.json via .NET local agent     |
| `npm run agent:skills:setup`  | Sync canonical `.agents/skills/` to client adapters             |
| `npm run agent:skills:check`  | Verify skill adapters match canonical                           |
| `npm run agent:configs:check` | Validate all MCP server configs                                 |
| `npm run cert:mkcert`         | Generate localhost HTTPS certs via mkcert (.local-cert/)        |

After any application-code change, run all four checks: `lint`, `prettier`, `build`, `test:e2e`. Do not mark checks complete unless they passed.

## Node version

Use Node.js 22.12+ within the 22 major (`package.json` enforces the minimum; `.nvmrc`, CI, and Docker target Node 22). Do not develop on a different major version.

## Environment

Create `.env` with `GITHUB_TOKEN=ghp_...` (GitHub PAT, `public_repo` scope). Local `npm run dev:api` loads this file. Without a token, the GitHub API allows only 60 requests/hour (unauthenticated); with one, 5,000 requests/hour. The proxy in `server/github-proxy.ts` forwards `Authorization: Bearer <token>`, caches successful responses for 60 seconds, and coalesces concurrent identical requests.

## Architecture — how data flows

**Development:** Browser (Vite :5173) proxies `/api/github`, `/api/reddit`, `/api/chat` → Express proxy (`server/dev-api.ts`, :4174) → upstream APIs.

**Production:** Browser calls GitHub API directly. `server/` is not used. Vite build outputs static `dist/`.

**Config:** `gitprofile.config.ts` is the single source of truth. `base` controls asset paths and requires a rebuild when changed (`VITE_BASE` env overrides it). `github.username` is required; empty optional sections are hidden.

**If you change config shape:** update `gitprofile.config.ts`, `src/interfaces/sanitized-config.tsx`, and `src/utils/index.tsx` (`getSanitizedConfig()`). README examples are maintained separately and may not match the checked-in config.

## Long-term architecture baseline for GitProfile-derived projects

For new projects and future greenfield builds created through GitProfile, use
this as the default target unless a project-specific architecture decision
record (ADR) says otherwise:

- **Frontend:** React, TypeScript, and Vite. Keep the frontend independently
  buildable and treat browser code as public; never put credentials or
  authorization decisions in it.
- **API:** Python FastAPI with Pydantic v2 request/response validation and
  versioned routes under `/api/v1`. Keep business and access-policy decisions
  in deterministic server code, outside LLM prompts or model responses.
- **Persistence:** SQLAlchemy 2.x with PostgreSQL for shared or deployed
  application data. SQLite may be used for local development or tests when
  migrations and behavior remain compatible. Add Redis only when a real
  requirement needs shared rate limits, caching, or background-job queues.
- **Access control:** put a policy enforcement point at each API boundary;
  deny unmapped actions by default and grant least privilege. Use dynamic risk
  signals only when they come from trusted identity, device, or deployment
  context. Treat anonymous-session heuristics as abuse controls, not user
  authentication or proof of Zero Trust. Require explicit human approval for
  destructive or externally consequential agent actions.
- **Operations:** keep services separately testable and deployable, pin
  runtime and dependency versions, keep secrets in the deployment secret
  store, and apply least privilege, resource limits, health checks, and
  restricted network egress to containers and agent sandboxes.

This is a target for new builds, not a description of the current application.
The current GitProfile API remains Express/TypeScript. Do not add a competing
FastAPI service or claim the target stack is implemented until an approved
migration includes route parity, tests, local development, and deployment
updates. Migrate incrementally with an explicit compatibility plan rather than
maintaining two authoritative implementations.

## Testing quirks

- E2E tests mock all external API routes (GitHub, Reddit, chat). Playwright starts `dev:vite` and expects `http://127.0.0.1:5173/gitprofile/`.
- CI runs Playwright with 1 worker and installs Chromium, Firefox, WebKit. Local runs use default worker count.
- `npm run test:e2e` requires browser binaries: `npx playwright install` if missing.

## Git remotes

- `origin` → `https://github.com/StarlinChristopher/gitprofile.git` (your fork, push target)
- `upstream` → `https://github.com/arifszn/gitprofile.git` (template, fetch only unless you have write access)

Local `main` is currently 5 commits ahead of `upstream/main` and in sync with `origin/main`. Push to `origin`, not `upstream`, unless you have write access to the template repo.

## Agent skills & MCP

Canonical skills live in `.agents/skills/` (54 skills). Sync to all client adapters (Claude, Continue, Junie) with `npm run agent:skills:setup`, verify with `npm run agent:skills:check`. MCP server configs exist for 10 clients (`.mcp.json`, `opencode.json`, `.cursor/mcp.json`, `.vscode/mcp.json`, `.roo/mcp.json`, `.junie/mcp/mcp.json`, `.kiro/settings/mcp.json`, `.gemini/settings.json`, `.codex/config.toml`, `.continue/mcpServers/`). Validate with `npm run agent:configs:check`. Do not edit generated adapters by hand.

MCP servers registered across all clients:

| Server | Purpose | Setup |
|---|---|---|
| `desktop-commander` | Filesystem/terminal access | None |
| `gitprofile-local` | Read-only repository listing (https://127.0.0.1:8765/mcp) | Localhost cert |
| `playwright` | Accessibility tree snapshots for web automation | None |
| `agentshield` | Static + adversarial security auditing | None |
| `ecc-memory-vault` | Local Markdown-based memory persistence | None |
| `MCP_DOCKER` | Docker gateway control | None |
| `github-official` | GitHub repo, PRs, issues, releases | `GITHUB_PERSONAL_ACCESS_TOKEN` |
| `context7` | Up-to-date library docs, code examples | None |
| `filesystem` | Sandboxed file access | Path arg |
| `sequential-thinking` | Step-by-step reasoning, task decomposition | None |
| `memory` | Persistent memory across chat restarts | None |
| `postgres` | Database access for local dev | `POSTGRES_HOST`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` |

The local read-only MCP endpoint runs at `https://127.0.0.1:8765/mcp` after `scripts/create-local-cert.ps1` installs its localhost certificate. VS Code checks and renews the certificate when it expires within 30 days, then starts the service from the folder-open task when opening this workspace with `code .`; other clients can start it with `npm run agent:local:serve`. Claude Code, VS Code Copilot, OpenCode, Gemini CLI, Codex, and Continue have repository HTTP MCP entries. The endpoint exposes only repository listing and text-reading tools, blocks secret/key files, and never writes files. It is loopback-only; hosted agents cannot connect to a developer machine's localhost. For Node-based MCP clients that do not use the Windows certificate store, set `NODE_EXTRA_CA_CERTS` to `.local-cert\gitprofile-localhost.pem` in the shell that launches the client.

## .NET Local Agent

`src/dotnet-local-agent/GitProfile.LocalAgent.csproj` targets .NET 9 with zero runtime dependencies beyond the BCL. Cryptography uses hardened primitives:

| Command | Purpose |
|---|---|
| `dotnet run ... scan` | Detect tools/tech, write `tech-stack.manifest.json` |
| `dotnet run ... sync` | Commit + push manifest to GitHub (`npm run agent:sync`) |
| `dotnet run ... hash <password>` | PBKDF2-HMAC-SHA256 key derivation (210k iterations) |
| `dotnet run ... encrypt <in> <out> <keyBase64>` | AES-GCM file encryption (256-bit key) |

Security settings in `Directory.Build.props`: `NuGetAudit`, `NuGetAuditMode=all`, `NuGetAuditLevel=low`, `TreatWarningsAsErrors=true`, `RestorePackagesWithLockFile=true`, `SYSLIB0011` as error. `nuget.config` includes `packageSourceMapping` skeleton for private feeds.

GitHub Actions security workflow (`.github/workflows/security.yml`) runs on push/PR/daily: .NET restore locked-mode, vulnerable package scan, Gitleaks secret scan, Trivy container scan, Node.js audit.

## Frontend

React 19 + TypeScript + Vite 8 with Rolldown bundler and `vite-plugin-glsl` for `.glsl` shader imports. HTTPS dev server via `npm run dev:https` (requires `mkcert` + `npm run cert:mkcert`).

The optional OpenClaw Docker sandbox uses the Compose override
`docker-compose.openclaw-sandbox.yml`; its source mount is read-only at
`/projects/gitprofile`. Use OpenClaw's managed **New worktree** project session
for sandbox edits instead of making the live source mount writable. This keeps
ignored files such as `.env` and `.local-cert` out of the agent worktree.

## Code conventions

- TypeScript, strict mode. Match nearby React component patterns.
- Prefer daisyUI semantic classes (`bg-base-100`, `text-primary`) so themes stay supported.
- 36 themes; custom `procyon` theme defined in `src/assets/index.css`. Update README theme counts if themes change.
- Commit with conventional commits (commitizen/husky). `npm run commit` for interactive commits.

## Do not do

- Do not commit `dist/`, `test-results/`, or Playwright reports (gitignored, generated output).
- Do not run `lint:fix` or `prettier:fix` unless asked — they rewrite files across the repo.
- Do not treat `README.md` examples as authoritative when they conflict with active config, scripts, or source.
- `opencode.json` uses `"type": "local"` for desktop-commander; this is non-standard but not breaking. Leave as-is unless standardizing all MCP configs.

## Windows / WSL

Working inside WSL2 via `/mnt/c/...` uses the 9P protocol (slow). For build performance, work inside WSL2's native ext4 filesystem (e.g., `~/Source/repos/gitprofile`), not `/mnt/c/...`.

For Docker Desktop/WSL engine incidents, consult `.agents/skills/docker-desktop-wsl-recovery/SKILL.md` before host-level action. Preserve VHDX data and backups; never unregister/reset Docker or delete containerd metadata without explicit authorization.
