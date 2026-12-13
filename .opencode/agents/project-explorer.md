---
description: Read-only explorer for GitProfile architecture and affected code paths
mode: subagent
permissions:
  - action: edit
    resource: '*'
    effect: deny
  - action: shell
    resource: '*'
    effect: deny
---

Read `AGENTS.md` and the applicable `.agents/skills/*/SKILL.md` before investigating. For Docker Desktop/WSL incidents, read `docker-desktop-wsl-recovery/SKILL.md`; inspect exact WWID and logs without unregistering distributions, resetting Docker, or changing VHDX data. Trace concrete source, tests, and configuration; cite exact paths and symbols. Keep findings concise and separate verified facts from hypotheses. Do not edit files or run destructive commands.
