---
trigger: always_on
description: Shared GitProfile project instructions and validation requirements
---

Follow repository `AGENTS.md` as the source of truth for architecture, conventions, and validation. Use applicable workflows in `.agents/skills/`: `project-maintenance`, `portfolio-configuration`, `browser-testing`, and `deployment-operations`.

## Tech stack

- React 19 + TypeScript
- Vite 8
- Tailwind CSS 4 + daisyUI 5
- Playwright E2E
- ESLint + Prettier
- Node.js 22 in CI and Docker; use Node.js 22 locally to match

Before editing, inspect `git status` and preserve unrelated changes. Keep edits scoped to the request. After any application-code change, run `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`; report unrun or failing checks accurately. Do not commit generated output from `dist/`, `test-results/`, or Playwright reports.
