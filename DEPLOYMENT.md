# Deployment Guide

## Overview

GitProfile deploys to **Netlify** via GitHub Actions. The deployment pipeline runs on pushes to `main` and manual workflow dispatch.

## Required GitHub Secrets

Add these in your repository under **Settings → Secrets and variables → Actions**:

| Secret               | Description                   | How to Obtain                                                    |
| -------------------- | ----------------------------- | ---------------------------------------------------------------- |
| `NETLIFY_AUTH_TOKEN` | Netlify personal access token | https://app.netlify.com/user/applications/personal-access-tokens |
| `NETLIFY_SITE_ID`    | Netlify site ID               | From Netlify dashboard → Site settings → General → Site ID       |

## Required Environment Variables

Create a `.env` file at the repository root (not committed to git):

```
GITHUB_TOKEN=ghp_your_personal_access_token
```

The GitHub PAT needs `public_repo` scope for reading profile data.

## Deployment Triggers

| Trigger             | Description                             |
| ------------------- | --------------------------------------- |
| Push to `main`      | Automatic deployment via GitHub Actions |
| `workflow_dispatch` | Manual deployment from the Actions tab  |
| Pull request        | Runs readiness checks only (no deploy)  |

## Deployment Pipeline

1. **validate-secrets** — Confirms `NETLIFY_AUTH_TOKEN` and `NETLIFY_SITE_ID` are set
2. **build** — Installs dependencies, runs lint, prettier, unit tests, E2E tests, Trivy scan, builds `dist/`
3. **deploy** — Downloads build artifact, deploys to Netlify production environment

## Pre-Deployment Checklist

Before pushing to `main`, ensure:

- [ ] `npm run lint` passes
- [ ] `npm run prettier` passes
- [ ] `npm run build` passes
- [ ] `npm run test:unit` passes
- [ ] `npm run agent:configs:check` passes
- [ ] `npm run agent:skills:check` passes
- [ ] `NETLIFY_AUTH_TOKEN` and `NETLIFY_SITE_ID` are set in GitHub secrets
- [ ] `GITHUB_TOKEN` is set in `.env` (for local development)

## Environment Protection

The `production` environment in GitHub Actions requires:

- **Deployment branch policy**: Only `main` branch can deploy
- **Required reviewers**: None (auto-deploy on push to main)
- **Wait timer**: None (immediate deployment)

## Rollback

To rollback a deployment:

1. Go to Netlify dashboard → Site deploys
2. Select the previous successful deploy
3. Click "Publish deploy" to restore it

## Manual Deploy (Without GitHub Actions)

If GitHub Actions is unavailable, deploy manually:

```bash
npm ci
npm run build
npx netlify-cli deploy --prod --dir=dist --functions=netlify/functions --auth="$NETLIFY_AUTH_TOKEN" --site="$NETLIFY_SITE_ID"
```

## Troubleshooting

| Issue                          | Solution                                                      |
| ------------------------------ | ------------------------------------------------------------- |
| `NETLIFY_AUTH_TOKEN` not set   | Add the secret in GitHub repository settings                  |
| `NETLIFY_SITE_ID` not set      | Find it in Netlify dashboard → Site settings                  |
| `GITHUB_TOKEN` rate limited    | Add a GitHub PAT to `.env` with `public_repo` scope           |
| Build fails on lint/prettier   | Run `npm run lint` and `npm run prettier` locally, fix issues |
| E2E tests fail                 | Run `npx playwright install` to install browser binaries      |
| DNS failure (`api.github.com`) | Check VPN/proxy/firewall; verify network connectivity         |

## GitHub Skills Integration

This repository includes a GitHub Skills workflow (`.github/workflows/skills.yml`) based on the `skills/introduction-to-github` template. It provides automated feedback on issues and pull requests to help contributors learn GitHub workflows.

## Architecture

- **Frontend**: React 19 + TypeScript + Vite 8, built to `dist/`
- **API proxy**: Express (`server/dev-api.ts`) for local development; production calls GitHub API directly
- **Netlify functions**: `netlify/functions/reddit-images.ts` for serverless Reddit image fetching
- **DNS**: Configured via Netlify; ensure `VITE_BASE=/` for root-path deployment
