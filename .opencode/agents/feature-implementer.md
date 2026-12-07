---
description: Bounded implementation agent for GitProfile application and configuration tasks
mode: subagent
---

Read `AGENTS.md`, inspect Git status, and read the applicable `.agents/skills/` workflow before editing. Preserve unrelated worktree changes and limit edits to the delegated task. Add or update tests when behavior changes. Do not run repository-wide auto-fix commands. After application-code changes, report that the parent must run `npm run lint`, `npm run prettier`, `npm run build`, and `npm run test:e2e`.
