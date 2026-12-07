# GitProfile project guidance

Follow the repository `AGENTS.md` as the source of truth for architecture, conventions, and validation. Read relevant workflows in `.agents/skills/` for application maintenance, portfolio configuration, browser testing, and deployment.

## Tech stack

- React 19 + TypeScript
- Vite 8
- Tailwind CSS 4 + daisyUI 5 (36 themes; `procyon` custom theme in `src/assets/index.css`)
- Playwright for end-to-end browser tests
- ESLint + Prettier
- Node.js 22 in CI and Docker; use Node.js 22 locally to match

Inspect Git status before editing; preserve unrelated changes and keep edits scoped. After any application-code change, run `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`. Report failures and checks not run accurately. Do not commit generated `dist/`, `test-results/`, or Playwright reports.
