# GitProfile repository instructions

GitProfile is a React and TypeScript portfolio built with Vite. Read the repository-root [`AGENTS.md`](../AGENTS.md) for the full architecture, active config, conventions, development commands, and deployment details before making changes. It is the shared source of truth for this repository.

## Tech stack

- React 19 + TypeScript
- Vite 8
- Tailwind CSS 4 + daisyUI 5
- Playwright E2E (`npm run test:e2e`)
- ESLint + Prettier
- Node.js 22 in CI and Docker; use Node.js 22 locally to match

The optional GitProfile local MCP endpoint is read-only and bound to `127.0.0.1`; it is unavailable to GitHub-hosted Copilot agent sessions. Do not claim a hosted agent can connect to a developer machine's localhost.

Skill paths are relative to the repository root and use the `SKILL.md` filename. Use the applicable project workflows: `.agents/skills/project-maintenance/SKILL.md`, `.agents/skills/portfolio-configuration/SKILL.md`, `.agents/skills/browser-testing/SKILL.md`, or `.agents/skills/deployment-operations/SKILL.md`.

Inspect Git status before editing and preserve unrelated changes. Keep edits scoped to the request. After any application-code change, run all four checks: `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`. Report failures and checks not run accurately. Do not commit generated `dist/`, `test-results/`, or Playwright reports.
