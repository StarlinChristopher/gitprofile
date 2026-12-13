# Spec: GitProfile Skill Distribution — V1

**Module ID:** `skill-distribution`  
**Status:** Approved  
**Capability map:** [`capability-map.md`](capability-map.md)  
**Prerequisite:** [`SPEC-client-inventory.md`](SPEC-client-inventory.md)

## Objective

Make GitProfile's repository skills discoverable and consistent across the
configured local and cloud coding clients while maintaining
`.agents/skills/` as the sole canonical source. Client-specific discovery
adapters may differ, but copied skill content must not silently drift.

## Tech Stack

- Canonical skills use `SKILL.md` files under `.agents/skills/`.
- Client-specific configuration and guidance use each provider's supported
  repository format.
- Windows local development and Linux-based cloud/CI environments must both
  be considered for path and link behavior.

## Commands

Existing project checks:

```sh
npm run lint
npm run prettier
npm run build
npm run test:unit
npm run test:e2e
```

Skill-specific validation or synchronization commands must be inventoried
before use. `skills-lock.json` is installer-managed and must not be edited by
hand.

## Project Structure

- `.agents/skills/*/SKILL.md` — canonical skill definitions.
- `.continue/skills/` and `.junie/skills/` — client skill discovery paths
  whose link/copy behavior must be verified on Windows and Linux.
- `opencode.json` — OpenCode skill discovery configuration.
- `.github/agents/`, `.github/copilot-instructions.md`, `.codex/`,
  `.cursor/`, `.roo/`, `.kiro/`, `.gemini/`, `.vscode/`, and `.junie/` —
  client agent profiles, rules, and instructions to inventory for skill
  references.
- `skills-lock.json` — installer-managed skill state.

## Code Style

Keep canonical skill content in `.agents/skills/<skill-name>/SKILL.md` and
reference it from consumers where supported. Preserve client-specific front
matter and instruction formats; do not rewrite skills merely to make
formatting identical across clients.

## Testing Strategy

- Confirm every canonical skill has its expected `SKILL.md` and unique name.
- Verify each consumer reference resolves to the canonical skill or to a
  documented platform adapter.
- Detect missing, stale, or divergent copies and invalid links/junctions.
- Check Windows and Linux path behavior for supported link mechanisms.
- Refresh installer-managed metadata only through its supported tool.
- Run repository formatting and relevant tests after changes to validators or
  synchronization tooling.

## Boundaries

- **Always:** keep `.agents/skills/` canonical; preserve platform-specific
  adapters; verify link targets; preserve unrelated user changes.
- **Ask first:** remove a skill, replace its canonical source, change the
  installer or synchronization mechanism, or add dependencies.
- **Never:** hand-edit `skills-lock.json`, commit generated tool caches, or
  silently maintain independent copies as competing sources of truth.

## Success Criteria

- All canonical skills are discoverable from each client that supports
  repository-level skills.
- Unsupported skill discovery is documented without claiming parity.
- Windows and Linux consumers resolve their intended paths.
- Stale copies, broken links, and missing references are detected by a
  repeatable check.
- Installer-managed state remains consistent without manual hash edits.

## Out of Scope (Deferred)

- Installing skills into user-global directories.
- Creating separate skill catalogs for clients that can consume the canonical
  source or a lightweight adapter.

## Open Questions

- Which clients require generated copies rather than links, and which
  supported installer command maintains those copies and lock metadata.
