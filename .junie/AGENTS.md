# GitProfile Junie guidance

Before acting, read the repository-root `AGENTS.md` and the applicable skill under `.agents/skills/`. The root file is authoritative for project architecture, conventions, scope, and validation.

## Tech stack

- React 19 + TypeScript
- Vite 8
- Tailwind CSS 4 + daisyUI 5
- Playwright E2E
- ESLint + Prettier
- Node.js 22 in CI and Docker; use Node.js 22 locally to match

Preserve unrelated working-tree changes and keep edits scoped. After application-code changes, run `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`; report failures and checks not run. Do not commit generated `dist/`, `test-results/`, or Playwright reports.
