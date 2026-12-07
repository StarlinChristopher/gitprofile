# AGENTS.md

Guidance for coding agents working in this repository.

## Project overview

GitProfile is a React and TypeScript portfolio built with Vite. The profile and repository data are fetched from the GitHub API at runtime. In development, Vite proxies `/api/github` to the local Express API proxy in `server/dev-api.ts`; production builds call GitHub directly from the browser. There is no application database.

This checkout is already configured as a portfolio. Keep its current identity and deployment settings unless the task asks to change them.

## Configuration

- `gitprofile.config.ts` holds portfolio content, links, SEO, analytics, blog settings, themes, PWA setting, and the Vite deployment `base`.
- `github.username` is required. Optional sections are generally hidden when their values are empty; check the matching rendering logic and config types before changing that behavior.
- `base` is consumed by `vite.config.ts` (with `VITE_BASE` taking precedence), so it affects generated asset paths and requires a rebuild. Use `/` for a domain-root deployment and `/<REPO_NAME>/` for a GitHub Pages project site. Docker builds accept `VITE_BASE` as a build argument.
- When changing config shape, update `gitprofile.config.ts`, `src/interfaces/sanitized-config.tsx`, `src/utils/index.tsx` (`getSanitizedConfig()`), and the relevant README documentation. The README example is maintained separately and may not match the checked-in config exactly; do not assume it is a verbatim copy.

## Project layout

| Path                                         | Purpose                                                                  |
| -------------------------------------------- | ------------------------------------------------------------------------ |
| `gitprofile.config.ts`                       | Active portfolio configuration                                           |
| `src/components/gitprofile.tsx`              | Root UI and GitHub profile/repository loading                            |
| `src/components/*/`                          | Portfolio sections and cards                                             |
| `src/interfaces/`                            | Data and sanitized config TypeScript interfaces                          |
| `src/utils/index.tsx`                        | Config sanitization and shared helpers                                   |
| `src/constants/default-themes.tsx`           | Default selectable theme names                                           |
| `src/assets/index.css`                       | Tailwind, daisyUI, and custom theme CSS                                  |
| `server/dev-api.ts`                          | Local GitHub API proxy; can also serve built files when `SERVE_STATIC=1` |
| `tests/`                                     | Playwright end-to-end tests                                              |
| `.github/workflows/`                         | Pages deployment and CI workflows                                        |
| `Dockerfile`, `docker-compose.yml`, `nginx/` | Optional containerized static-site/API deployment                        |

There are 36 configured themes: 35 daisyUI themes and the custom `procyon` theme. The dropdown is controlled by `themeConfig.themes` in the config; custom theme definitions are in `src/assets/index.css`. Update both README theme counts if the available themes change.

## Development and checks

Node.js 22 is used in CI and Docker; use Node.js 22 for local development to match the verified toolchain.

```sh
npm ci                 # install from the lockfile
npm run dev            # starts API proxy and Vite together
npm run dev:api        # local API proxy alone, default 127.0.0.1:4174
npm run dev:vite       # Vite alone, default 127.0.0.1:5173
npm run test:e2e       # Playwright suite
npx playwright install # install local browser binaries if needed
npm run lint           # ESLint, zero warnings allowed
npm run prettier       # Prettier check
npm run build          # TypeScript check, then Vite production build
```

Vite defaults to `http://127.0.0.1:5173` and this checkout's configured base path is `/gitprofile/`. The Playwright configuration starts `dev:vite` and expects `http://127.0.0.1:5173/gitprofile/`; Playwright routes GitHub API responses in tests. It defines six projects: Chromium, Firefox, WebKit, and three mobile profiles. Local runs use Playwright's default worker count; CI sets one worker and installs Chromium, Firefox, and WebKit before running the suite.

Windows helper scripts are under `scripts/`:

- `test-low-resource.ps1` runs Playwright with one worker, line reporting, and tracing off. It runs Chromium only by default; `-AllProjects` runs all configured projects. `-CleanArtifacts` removes generated test/cache output.
- `free-memory.ps1 -ListOnly` reports large processes and selected cleanup targets without stopping anything. Test-process cleanup is scoped to commands whose command line contains this repository path. `-CloseBrowsers`, `-CloseVSCode`, and `-CloseIntelliJ` explicitly opt in to closing those user applications.
- `optimize-resources.ps1` is preview-safe with `-WhatIf`. Cleanup and process termination are opt-in switches. Repo process/browser cleanup must be scoped to this repository; `-StopRepoBrowserProcesses` (legacy alias `-StopAllBrowserProcesses`) only targets Playwright browser command lines that include this repository path. `-StopAllBrowserProcesses` is not intended to close unrelated browser sessions. `-CleanNpmCache` clears the user-wide npm cache; use only when that side effect is intended. `-CleanUserTemp` removes aged user temp items and should be used cautiously.

The `test-deploy.yml` workflow runs on pushes to `main`, pull requests targeting `main`, and manual dispatch. It performs `npm audit --audit-level=moderate`, Playwright end-to-end tests, lint, Prettier check, and build. The separate Pages deployment workflow runs on pushes to `main` and manual dispatch; it installs with `npm ci`, builds `dist/`, and deploys that artifact to GitHub Pages. Run lint, Prettier, build, and relevant end-to-end tests for code changes when practical; report any checks not run. Do not use `lint:fix` or `prettier:fix` unless asked, since they rewrite files.

## Deployment and generated output

- `.github/workflows/deploy.yml` deploys to GitHub Pages using Actions. The repository's Pages source must be set to **GitHub Actions**.
- The Docker build has separate `api-runtime` and `nginx-runtime` stages. `docker-compose.yml` exposes Nginx at port 8080 and proxies `/api/github/` to the API service. Set `VITE_BASE` appropriately when building for a non-root path.
- `dist/` and Playwright reports/results are generated and ignored. Do not commit generated output.
- Unauthenticated GitHub API requests can be rate-limited (HTTP 403). The application displays a rate-limit error; this is not necessarily a code defect.
- Blog articles are loaded through `@arifszn/blog-js`. The default sanitized limit is 5; the current README says the upstream-supported maximum is 10.

## Agents, delegation, and skills

Codex project subagents are configured in `.codex/agents/`; `.codex/config.toml` enables delegation with a four-agent concurrency cap. Available specialists are `project_explorer` (read-only architecture tracing), `code_reviewer` (read-only risk review), `feature_implementer` (bounded implementation), and `test_specialist` (Playwright and check diagnosis). OpenCode subagents live in `.opencode/agents/`; explorer and reviewer profiles deny edits and shell use, while the test specialist denies edits. Keep delegation scoped to independent tasks; prefer read-only parallel exploration/review/testing, and assign overlapping file edits to one writer to avoid conflicts.

Reusable project skills live in `.agents/skills/`: `project-maintenance` for application changes, `portfolio-configuration` for portfolio settings, `browser-testing` for Playwright, and `deployment-operations` for Pages/Docker/Nginx. OpenCode explicitly scans this directory through the root `opencode.json`. The primary agent and any delegated subagent should follow applicable skills along with this file. `CLAUDE.md` and `GEMINI.md` import this shared guidance.

After any application-code change, run all four checks: `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`. Do not mark checks complete unless they passed; report failures and any checks not run.

## Code conventions and repository care

Use TypeScript and match nearby React component patterns. Prefer daisyUI semantic theme classes (such as `bg-base-100` and `text-primary`) so the configured themes remain supported. Prettier settings are in `.prettierrc`; ESLint and Prettier checks are part of CI.

Inspect `git status` before editing. Preserve unrelated user changes, and keep task edits limited to the requested files. Do not treat `README.md` examples or older guidance as authoritative when they conflict with the active config, package scripts, source, or workflows.
