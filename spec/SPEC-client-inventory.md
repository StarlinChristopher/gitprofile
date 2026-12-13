# Spec: GitProfile Agent Client Inventory — V1

**Module ID:** `client-inventory`  
**Status:** Approved  
**Capability map:** [`capability-map.md`](capability-map.md)

## Objective

Produce a reviewable inventory of the AI coding clients configured in the
GitProfile repository, including each client's MCP configuration, skill
discovery mechanism, local/cloud role, configuration format, and validation
method. This inventory is the shared input for the MCP and skill-distribution
modules.

Success means contributors can identify which repository files configure a
client and how to verify that integration without exposing credentials.

## Tech Stack

- Repository configuration formats: JSON, TOML, YAML, Markdown, and platform
  specific skill/configuration conventions.
- Local development and checks: Node.js 22, npm, Git, and provider CLIs when
  installed.
- Cloud surfaces: repository-hosted agent profiles and other configured
  repository integrations; no assumption of authenticated remote access.

## Commands

Existing repository checks:

```sh
npm run lint
npm run prettier
npm run build
npm run test:unit
npm run test:e2e
```

The inventory phase will identify configuration-specific validation commands.
Do not document a command as available until it exists and has been verified.

## Project Structure

- `.agents/skills/` — canonical project skill source.
- `.continue/`, `.junie/`, `.codex/`, `.opencode/`, `.cursor/`, `.vscode/`,
  `.roo/`, `.kiro/`, and `.gemini/` — configured client surfaces.
- `.mcp.json`, `.continue/mcpServers/`, `opencode.json`, and client-specific
  MCP settings — repository MCP definitions.
- `.github/agents/` and `.github/copilot-instructions.md` — GitHub-hosted
  agent profiles and instructions.
- `docs/intent/` and `spec/` — approved intent, capability map, and specs.

The inventory must distinguish configuration files from runtime/user settings
and record their owner and intended scope.

## Code Style

Keep the inventory concise and use explicit repository-relative paths. For
example, preserve the existing OpenCode skill source declaration:

```json
"skills": ["./.agents/skills"]
```

Record formats and client-specific differences instead of normalizing them
away.

## Testing Strategy

- Check each discovered configuration path against the working tree.
- Record configuration format and a safe validation method for each entry.
- Redact secret values; record environment-variable names only when needed.
- Review the resulting inventory for duplicate, stale, or undocumented
  client entrypoints.
- Use the existing formatting check for Markdown changes.

## Boundaries

- **Always:** inventory before editing integrations; use repository-relative
  paths; keep credentials redacted; preserve unrelated user changes.
- **Ask first:** remove a configured client, change a server's purpose, add a
  dependency, or modify user-global/cloud account settings.
- **Never:** include secret values in the inventory or commit local-only
  credentials and runtime state.

## Success Criteria

- Every repository-configured client surface is listed with its MCP and skill
  entrypoints, or explicitly marked as not supporting one of them.
- Local and cloud scope is distinguished without implying that remote
  authentication has been tested.
- Secret values are absent from the inventory.
- The MCP and skill-distribution specs can reference this inventory without
  guessing client coverage.

## Out of Scope (Deferred)

- Adding clients or MCP servers not already configured in the repository.
- Provisioning hosted services, credentials, or user-global configuration.

## Open Questions

- Whether any configured cloud client depends on account-level configuration
  that is intentionally absent from the repository; inventory and report this
  without attempting to provision it.
