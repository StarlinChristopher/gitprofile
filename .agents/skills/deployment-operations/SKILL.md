---
name: deployment-operations
description: Work on GitProfile GitHub Pages, Docker, Compose, Nginx, build settings, or deployment workflows.
---

# Deployment operations

1. Inspect `vite.config.ts`, `Dockerfile`, `docker-compose.yml`, `nginx/`, and relevant `.github/workflows/` before editing deployment behavior.
2. GitHub Pages uses GitHub Actions and publishes the Vite `dist/` artifact. Keep `gitprofile.config.ts` `base` and generated asset paths consistent with the target URL.
3. Docker uses `api-runtime` and `nginx-runtime` build stages. Compose publishes Nginx on host port 8080; Nginx proxies `/api/github/` to the API service. Preserve health checks and service dependency behavior unless intentionally changing them.
4. Keep development API proxy behavior in `server/dev-api.ts` aligned with Nginx proxy routes. Do not expose the development API service directly unless requested.
5. For deployment-only changes, run the most relevant build/config validation and describe what was not exercised. For any application-code change, run `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`.
6. Do not commit `dist/`, test output, credentials, or local environment files.
