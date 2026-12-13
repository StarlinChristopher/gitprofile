# Spec: GitProfile MCP Configurations — V1

**Module ID:** `mcp-configs`  
**Status:** Approved  
**Capability map:** [`capability-map.md`](capability-map.md)  
**Prerequisite:** [`SPEC-client-inventory.md`](SPEC-client-inventory.md)

## Objective

Make every repository-configured MCP definition valid for its owning client
and usable within its intended local or cloud environment. Preserve each
provider's native schema, transport, command, and server set; do not make
different clients artificially identical.

## Tech Stack

- Repository configuration formats include JSON, TOML, and YAML.
- Node.js 22 and npm are the project's local/CI toolchain.
- MCP server launch behavior is client- and transport-specific.

## Commands

Existing project checks:

```sh
npm run lint
npm run prettier
npm run build
npm run test:unit
npm run test:e2e
```

The implementation must document exact config-validation and local smoke-test
commands after confirming that the required CLIs and parsers are available.
Do not add dependencies without approval.

## Project Structure

Candidate repository MCP surfaces identified for inventory include:

- `.mcp.json`
- `.continue/mcpServers/`
- `.codex/config.toml`
- `.cursor/mcp.json`
- `.vscode/mcp.json`
- `.roo/mcp.json`
- `.junie/mcp/`
- `.kiro/settings/mcp.json`
- `.gemini/settings.json`
- `opencode.json`

The `client-inventory` module will confirm which entries are active and how
each is consumed.

## Code Style

Keep each MCP definition in its owning client's native format. Use
environment-variable references for secrets and retain the existing
provider-specific transport shape. Never copy secret values into examples,
logs, or tests.

## Testing Strategy

- Parse every repository MCP config using a validator appropriate to its
  format and client schema.
- Verify local executable paths and referenced repository paths without
  starting services that need credentials.
- Smoke-test local, credential-free MCP launches when the client/server
  executable is available.
- Validate cloud/remote definitions statically when authentication or remote
  service access is unavailable; state this limitation explicitly.
- Run `npm run prettier` for configuration formatting and the relevant
  repository checks after any validator or script change.

## Boundaries

- **Always:** preserve provider-specific support, redact secrets, and report
  unavailable local tools or remote authentication plainly.
- **Ask first:** add/remove MCP servers, change server capabilities or
  transports, add packages, or alter user-global and account-level settings.
- **Never:** bypass operating-system execution policy, hardcode credentials,
  or claim a remote service was smoke-tested without access.

## Success Criteria

- Every inventory-confirmed MCP configuration parses and satisfies the
  applicable client schema.
- Repository-relative paths and local commands resolve for their intended
  environment, or are explicitly documented as unavailable.
- Existing distinct server sets and transports are preserved.
- No secret values are introduced or printed by validation.
- Cloud checks distinguish static validation from authenticated runtime
  verification.

## Out of Scope (Deferred)

- Provisioning or managing external MCP hosting, accounts, or credentials.
- Adding servers that are not already repository-configured.

## Open Questions

- Which configured local servers can be smoke-tested in CI without installing
  provider-specific clients or granting additional permissions.
