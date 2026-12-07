---
name: GitProfile project guidance
description: Apply GitProfile architecture, change-scope, and verification rules to coding tasks.
alwaysApply: true
---

Follow the repository's `AGENTS.md` as the source of truth. Read relevant workflows in `.agents/skills/` for application maintenance, portfolio configuration, browser testing, or deployment.

## Tech stack

- React 19 + TypeScript
- Vite 8
- Tailwind CSS 4 + daisyUI 5
- Playwright E2E
- ESLint + Prettier
- Node.js 22 in CI and Docker; use Node.js 22 locally to match

Inspect Git status before editing and preserve unrelated changes. After any application-code change, run `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`; accurately report failures and checks not run. Do not commit generated `dist/`, `test-results/`, or Playwright reports.
