# Capability Map: GitProfile Agent Tooling

**Status:** Approved  
**Date:** 2026-12-10

| Module ID            | Responsibility                                                             | Depends on         |
| -------------------- | -------------------------------------------------------------------------- | ------------------ |
| `client-inventory`   | Identify repository-configured clients and their MCP/skill entrypoints     | —                  |
| `mcp-configs`        | Validate and repair provider-compatible MCP configurations                 | `client-inventory` |
| `skill-distribution` | Keep `.agents/skills/` canonical and repair client skill discovery/linking | `client-inventory` |

Build order: `client-inventory` → `mcp-configs` and `skill-distribution` in
parallel. Preserve provider-specific configuration formats, transports, and
supported server sets.
