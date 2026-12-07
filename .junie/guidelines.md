# GitProfile Junie guidance

Before making changes, read the repository-root `AGENTS.md` and the applicable workflow under `.agents/skills/`. The root guidance is authoritative for architecture, conventions, scope, and validation.

## Tech stack

- React 19 + TypeScript
- Vite 8
- Tailwind CSS 4 + daisyUI 5
- Playwright E2E
- ESLint + Prettier
- Node.js 22 in CI and Docker; use Node.js 22 locally to match

Inspect Git status and preserve unrelated changes. Keep edits scoped to the task. After any application-code change, run all four checks: `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`. Report failures and checks not run; do not claim unrun checks passed. Do not commit generated `dist/`, `test-results/`, or Playwright reports.
