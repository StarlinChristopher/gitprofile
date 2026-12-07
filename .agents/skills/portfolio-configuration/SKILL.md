---
name: portfolio-configuration
description: Customize the GitProfile portfolio content, profile, links, projects, themes, SEO, and deployment base. Use when editing gitprofile.config.ts or explaining portfolio setup.
---

# Portfolio configuration

1. Read `gitprofile.config.ts` and inspect relevant rendering/sanitization code before changing values.
2. For content-only customization, edit `gitprofile.config.ts`; do not edit React components to change profile details or portfolio entries.
3. Preserve the configured GitHub username, repository identity, and deployment target unless the user explicitly asks to change them.
4. Ensure `base` matches the deployment path: `/` for a domain-root site, `/<REPO_NAME>/` for a GitHub Pages project site. `VITE_BASE` can override it during a Vite/Docker build; rebuild after changing the base.
5. Keep links, project identifiers, and theme names consistent with their expected schema. Empty optional sections generally hide those sections; confirm behavior before assuming.
6. When adding or changing config fields, update `src/interfaces/sanitized-config.tsx`, `src/utils/index.tsx`, and related README docs. The README config example may be stale; compare it to actual code.
7. For changes to application code, also follow the `project-maintenance` skill and run lint, Prettier, build, and Playwright E2E checks.
