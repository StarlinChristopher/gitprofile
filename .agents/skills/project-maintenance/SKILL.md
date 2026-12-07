---
name: project-maintenance
description: Make focused changes to the GitProfile React, TypeScript, and Vite application. Use for application features, bugs, config schema changes, UI, API proxy, or deployment integration.
---

# Project maintenance

1. Read the relevant source, tests, and configuration before editing. Check `git status --short`; preserve unrelated user changes.
2. Treat `gitprofile.config.ts` as the active portfolio config. For config shape changes, update its type in `src/interfaces/sanitized-config.tsx`, sanitization in `src/utils/index.tsx`, and relevant README documentation.
3. Match existing TypeScript and React patterns. Use daisyUI semantic theme classes instead of fixed palette colors so all configured themes remain usable.
4. Add or update Playwright coverage for user-visible behavior, API loading/error states, and responsive flows as appropriate. Tests use a local Vite server at `http://127.0.0.1:5173/gitprofile/` and mock GitHub API calls.
5. After any application-code change, run all four checks: `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`. Fix failures caused by the change and rerun the relevant checks; report any remaining failures accurately.
6. Do not run auto-fix formatting/lint commands on unrelated files. Do not commit generated `dist/`, `test-results/`, or Playwright reports.

## Relevant locations

- UI: `src/components/`
- Config: `gitprofile.config.ts`, `src/interfaces/sanitized-config.tsx`, `src/utils/index.tsx`
- Development API proxy: `server/dev-api.ts`
- Browser tests: `tests/`, `playwright.config.ts`
- Build and deploy: `vite.config.ts`, `Dockerfile`, `docker-compose.yml`, `nginx/`, `.github/workflows/`
