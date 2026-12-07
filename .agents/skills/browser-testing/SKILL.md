---
name: browser-testing
description: Add, diagnose, and run GitProfile Playwright end-to-end browser tests across desktop and mobile projects.
---

# Browser testing

1. Inspect `playwright.config.ts`, test specs, and the relevant UI/API code before writing or changing tests.
2. Tests run from `tests/`. The config starts `npm run dev:vite` at `http://127.0.0.1:5173` and expects the app under `/gitprofile/`.
3. Mock GitHub endpoints with Playwright route handlers; do not make browser tests depend on GitHub availability, account state, or API rate limits.
4. Cover the primary success flow and relevant loading, empty, not-found, rate-limit, and generic failure states. Use accessible roles/names and stable visible behavior rather than implementation details.
5. Run `npm run test:e2e` after test or application changes. The suite uses six projects: Chromium, Firefox, WebKit, and mobile Chromium, Firefox, and WebKit. CI uses one worker; local runs use Playwright's default worker count. Confirm browser binaries are installed if a project cannot launch.
6. After any application-code change, also run `npm run lint`, `npm run prettier`, and `npm run build`; report every check and any failure.
7. Keep generated traces and reports in their ignored output directories; do not commit them.
