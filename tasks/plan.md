# Implementation Plan: GitProfile Agent Tooling

Source specs:

- `spec/SPEC-client-inventory.md`
- `spec/SPEC-mcp-configs.md`
- `spec/SPEC-skill-distribution.md`
- `spec/capability-map.md`

## Overview

Inventory every repository-configured local and cloud agent client, then
validate and repair its MCP and skill-discovery integrations. Keep provider
formats and supported server sets distinct, `.agents/skills/` canonical, and
verification safe for both Windows development and Linux-based CI.

## Architecture Decisions

- Keep `.agents/skills/` as the sole canonical skill source; use supported
  links or installer-managed adapters where a client cannot consume it
  directly.
- Preserve native MCP schemas, transports, and configured server sets rather
  than forcing all clients to use one common configuration.
- Validate cloud configuration statically when authentication is unavailable;
  never claim remote runtime verification without access.
- Do not add dependencies or provision services without approval. Use the
  existing skill installer for `skills-lock.json`.

## Task List

### Phase 1: Inventory and validation foundations

- [x] `client-inventory`: Map configured clients, MCP files, skill discovery,
      runtime scope, and safe checks.
- [x] `mcp-validation`: Add tests and a repeatable, secret-safe MCP config
      validator.
- [ ] `skill-validation`: Add tests and a repeatable check for canonical skill
      metadata, references, and platform-specific links.

### Checkpoint: Inventory

- [ ] Every repo-configured client surface is accounted for.
- [ ] No credential values are recorded.
- [ ] Validation approach does not require unapproved dependencies or
      permissions.

### Phase 2: Provider-specific repairs

- [ ] `mcp-json-core`: Repair only inventory-confirmed issues in the root,
      Cursor, VS Code, Roo, and Junie JSON MCP configurations.
- [ ] `mcp-secondary`: Repair only inventory-confirmed issues in Codex, Kiro,
      Gemini, Continue, and OpenCode MCP configurations.
- [ ] `skills-continue`: Make Continue skill discovery resolve from the
      canonical source using its supported local/cloud behavior.
- [ ] `skills-claude-cline`: Make Claude Code and Cline skill discovery resolve
      from the canonical source through their documented shared adapter.
- [ ] `skills-junie`: Make Junie skill discovery resolve from the canonical
      source using its supported local/cloud behavior.
- [ ] `skills-local-profiles`: Align Codex and Cursor skill references without
      changing unrelated profile behavior.
- [ ] `skills-cloud-profiles`: Align GitHub-hosted agent instructions with the
      canonical skill source.
- [ ] `skills-root-guidance`: Correct root guidance only where inventory finds
      stale skill references.

### Checkpoint: Integrations

- [ ] MCP configurations pass their format/client validation.
- [ ] Canonical skills resolve for each supported repository client.
- [ ] Windows and Linux link/path behavior is verified or its limitation is
      documented.

### Phase 3: CI and end-to-end verification

- [ ] `ci-validation`: Run the new secret-safe configuration checks in
      Test Deployment.
- [ ] `final-verification`: Run affected unit, formatting, lint, build, and
      browser checks; document local-only and cloud-only constraints.

### Checkpoint: Complete

- [ ] All spec success criteria are met.
- [ ] No global settings, credentials, or external services were changed.
- [ ] Plan is ready for implementation review.

## Risks and Mitigations

| Risk                                                          | Impact | Mitigation                                                                    |
| ------------------------------------------------------------- | ------ | ----------------------------------------------------------------------------- |
| Client config schemas or skill discovery differ               | High   | Inventory each provider and preserve its native format                        |
| Windows junctions behave differently in Linux cloud checkouts | High   | Verify tracked targets and both OS behaviors before choosing an adapter       |
| Some MCP servers require credentials or unavailable clients   | Medium | Run static checks and only smoke-test credential-free local servers           |
| A parser or provider CLI is missing                           | Medium | Prefer installed tooling; ask before adding dependencies or bypassing policy  |
| Existing worktree contains broad unrelated edits              | High   | Stage and edit only files identified by this plan; preserve all other changes |

## Open Questions

- Inventory must determine which configured clients need generated skill
  adapters and which installer command maintains them.
- Inventory must identify which local MCP servers can be tested without
  provider-specific credentials or additional permissions.

## Task List Target

Detailed task acceptance criteria and dependencies are recorded in
`tasks/todo.md`.
