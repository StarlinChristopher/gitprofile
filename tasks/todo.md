# GitProfile Agent Tooling Tasks

## Task `client-inventory`: Inventory configured clients

**Description:** Create a safe inventory of repository-local and hosted agent
clients, MCP configuration paths, skill discovery mechanisms, and validation
methods.

**Acceptance criteria:**

- [x] Every configured client surface is listed with its format, role, and
      skill/MCP support.
- [x] Missing repository-level MCP or skill support is distinguished from
      account-level configuration.
- [x] No secret values are included.

**Verification:**

- [x] Cross-check inventory paths against the working tree.
- [x] Review all references and environment-variable names for secret values.
- [x] `npx prettier --check docs/agent-tooling/client-inventory.md`

**Dependencies:** None  
**Files likely touched:**

- `docs/agent-tooling/client-inventory.md`

**Estimated scope:** Small

## Task `mcp-validation`: Add MCP config validation

**Description:** Add a testable, repeatable validator for inventory-confirmed
MCP files that checks syntax, basic server structure, and secret-safe error
handling without launching authenticated services.

**Acceptance criteria:**

- [x] JSON and TOML syntax and server structure are checked; YAML syntax is
      checked with existing tooling.
- [x] Tests cover malformed content, missing required structure, and
      environment-value redaction without printing secret values.
- [x] Static validation is clearly distinguished from runtime smoke tests.

**Verification:**

- [x] `npm run test:unit -- tests/agent-configs.unit.test.ts`
- [x] `npx prettier --check scripts/agent-configs.mjs tests/agent-configs.unit.test.ts`
- [x] Run the validator against each inventory-confirmed MCP config; it
      detects the confirmed OpenCode incompatibility documented in the inventory.

**Dependencies:** `client-inventory`  
**Files likely touched:**

- `scripts/agent-configs.mjs`
- `tests/agent-configs.unit.test.ts`

**Estimated scope:** Small

## Task `mcp-json-core`: Repair core JSON MCP configs

**Description:** Correct only confirmed issues in the root, Cursor, VS Code,
Roo, and Junie MCP JSON configurations.

**Acceptance criteria:**

- [ ] Each changed file passes its client-specific structural validation.
- [ ] Existing provider-specific server sets and transports are preserved.
- [ ] No credential values or unrelated settings are changed.

**Verification:**

- [ ] Run the MCP validator for the five target configs.
- [ ] Use installed client validators where available; record unavailable
      clients without bypassing operating-system policy.
- [ ] `git diff --check`

**Dependencies:** `client-inventory`, `mcp-validation`  
**Files likely touched:**

- `.mcp.json`
- `.cursor/mcp.json`
- `.vscode/mcp.json`
- `.roo/mcp.json`
- `.junie/mcp/mcp.json`

**Estimated scope:** Medium

## Task `mcp-secondary`: Repair secondary MCP configs

**Description:** Correct only confirmed issues in the Codex, Kiro, Gemini,
Continue, and OpenCode MCP configurations.

**Acceptance criteria:**

- [ ] Each changed file passes its client-specific structural validation.
- [ ] Existing provider-specific server sets and transports are preserved.
- [ ] Any local command that cannot be tested is explicitly documented.

**Verification:**

- [ ] Run the MCP validator for the five target configs.
- [ ] Smoke-test credential-free local commands when their clients are
      installed.
- [ ] `git diff --check`

**Dependencies:** `client-inventory`, `mcp-validation`  
**Files likely touched:**

- `.codex/config.toml`
- `.kiro/settings/mcp.json`
- `.gemini/settings.json`
- `.continue/mcpServers/desktop-commander.yaml`
- `opencode.json`

**Estimated scope:** Medium

## Task `skill-validation`: Validate canonical skills and consumers

**Description:** Add focused tests for canonical skill metadata and all
inventory-confirmed client references, detecting missing or stale consumers
without editing installer-generated metadata directly.

**Acceptance criteria:**

- [ ] Canonical `.agents/skills/*/SKILL.md` entries are checked for required
      metadata and unique names.
- [ ] Missing, stale, and unresolved client references are reported clearly.
- [ ] `skills-lock.json` is only refreshed through the supported installer.

**Verification:**

- [ ] `npm run test:unit -- tests/skills-distribution.unit.test.ts`
- [ ] Run the validator against the canonical skill directory and consumers.
- [ ] `npm run prettier`

**Dependencies:** `client-inventory`  
**Files likely touched:**

- `scripts/validate-skill-distribution.mjs`
- `tests/skills-distribution.unit.test.ts`

**Estimated scope:** Small

## Task `skills-continue`: Repair Continue skill discovery

**Description:** Make Continue consume the canonical skills or a documented,
supported adapter that remains valid in local Windows and cloud/Linux
checkouts.

**Acceptance criteria:**

- [ ] Every intended skill resolves from the canonical source or a
      reproducible adapter.
- [ ] No independent skill copy is left as a competing source of truth.
- [ ] Setup and verification steps are documented.

**Verification:**

- [ ] Run the skill-distribution validator for Continue.
- [ ] Verify link/path behavior on Windows and Linux CI.
- [ ] Check the Continue MCP YAML format if changed.

**Dependencies:** `client-inventory`, `skill-validation`  
**Files likely touched:**

- `.continue/skills/`
- `.continue/config.json` or the discovered Continue skill settings
- `docs/agent-tooling/client-inventory.md`

**Estimated scope:** Medium

## Task `skills-claude-cline`: Add shared Claude Code and Cline skill adapter

**Description:** Expose the canonical skills through `.claude/skills/`, the
documented repository skill directory shared by Claude Code and Cline.

**Acceptance criteria:**

- [ ] Every generated adapter resolves to `.agents/skills/`.
- [ ] Setup is reproducible on Windows and Linux without copying skill content.
- [ ] Cloud support is described only where the provider documents it.

**Verification:**

- [ ] Run the skill-distribution validator for the shared adapter.
- [ ] `npm run test:unit -- tests/skills-distribution.unit.test.ts`
- [ ] Check the Claude Code and Cline skill path references.

**Dependencies:** `client-inventory`, `skill-validation`  
**Files likely touched:**

- `.claude/skills/`
- `scripts/skill-distribution.mjs`
- `docs/agent-tooling/client-inventory.md`

**Estimated scope:** Small

## Task `skills-junie`: Repair Junie skill discovery

**Description:** Make Junie consume the canonical skills or a documented,
supported adapter that remains valid in local Windows and cloud/Linux
checkouts.

**Acceptance criteria:**

- [ ] Every intended skill resolves from the canonical source or a
      reproducible adapter.
- [ ] Junie guidance accurately identifies repository skill paths.
- [ ] No installer-managed metadata is edited by hand.

**Verification:**

- [ ] Run the skill-distribution validator for Junie.
- [ ] Verify link/path behavior on Windows and Linux CI.
- [ ] `npx prettier --check .junie/AGENTS.md .junie/guidelines.md`

**Dependencies:** `client-inventory`, `skill-validation`  
**Files likely touched:**

- `.junie/skills/`
- `.junie/AGENTS.md`
- `.junie/guidelines.md`

**Estimated scope:** Medium

## Task `skills-local-profiles`: Align local agent skill references

**Description:** Correct stale or inconsistent skill references in Codex and
Cursor instructions while preserving each client's profile behavior and
format.

**Acceptance criteria:**

- [ ] Every skill reference resolves to the canonical source or documented
      adapter.
- [ ] Local profiles do not claim unsupported discovery behavior.
- [ ] Changes are limited to confirmed stale references.

**Verification:**

- [ ] Run the skill-distribution validator for Codex and Cursor.
- [ ] `npx prettier --check .codex/agents .cursor/rules`
- [ ] Review only inventory-confirmed stale references.

**Dependencies:** `client-inventory`, `skill-validation`  
**Files likely touched:**

- `.codex/agents/`
- `.cursor/rules/`

**Estimated scope:** Medium

## Task `skills-cloud-profiles`: Align GitHub-hosted agent references

**Description:** Correct stale or inconsistent skill references in GitHub
Copilot instructions and agent profiles, preserving the hosted clients'
supported formats and behavior.

**Acceptance criteria:**

- [ ] Every skill reference resolves to the canonical source or documented
      adapter.
- [ ] Cloud profiles do not claim unsupported discovery behavior.
- [ ] Changes are limited to confirmed stale references.

**Verification:**

- [ ] Run the skill-distribution validator for GitHub agent profiles.
- [ ] `npm run prettier`
- [ ] Review the affected GitHub-hosted instructions.

**Dependencies:** `client-inventory`, `skill-validation`  
**Files likely touched:**

- `.github/copilot-instructions.md`
- `.github/agents/gitprofile-explorer.agent.md`
- `.github/agents/gitprofile-implementer.agent.md`
- `.github/agents/gitprofile-reviewer.agent.md`
- `.github/agents/gitprofile-test.agent.md`

**Estimated scope:** Medium

## Task `skills-root-guidance`: Check root skill guidance

**Description:** Update the root `AGENTS.md` only where the inventory confirms
that client skill references or supported discovery behavior are stale.

**Acceptance criteria:**

- [ ] Root guidance points to the canonical skills and accurate client
      adapters.
- [ ] Unrelated project architecture and deployment instructions remain
      unchanged.

**Verification:**

- [ ] Run the skill-distribution validator against root guidance references.
- [ ] `npx prettier --check AGENTS.md`
- [ ] Compare the diff to confirm the change is limited to stale skill
      references.

**Dependencies:** `client-inventory`, `skill-validation`  
**Files likely touched:**

- `AGENTS.md`

**Estimated scope:** Small

## Task `ci-validation`: Gate config checks in CI

**Description:** Add repeatable MCP and skill-distribution validation to the
existing Test Deployment workflow without introducing secrets or changing
deployment triggers.

**Acceptance criteria:**

- [ ] CI validates all repository MCP definitions and skill references.
- [ ] CI does not launch authenticated cloud services.
- [ ] Failures block the workflow and identify the invalid file/reference.

**Verification:**

- [ ] `npm run test:unit`
- [ ] `npm run prettier`
- [ ] Run the updated Test Deployment workflow on a pull request.

**Dependencies:** `mcp-validation`, `mcp-json-core`, `mcp-secondary`,
`skill-validation`, `skills-continue`, `skills-claude-cline`, `skills-junie`,
`skills-local-profiles`, `skills-cloud-profiles`, `skills-root-guidance`  
**Files likely touched:**

- `package.json`
- `.github/workflows/test-deploy.yml`

**Estimated scope:** Small

## Task `final-verification`: Verify all integrations

**Description:** Run the targeted checks for all local and cloud repository
surfaces, document environment limits, and confirm the final scope against the
approved specs.

**Acceptance criteria:**

- [ ] All spec success criteria have evidence.
- [ ] Windows-only and remote-authentication limitations are documented.
- [ ] Generated test output and local credentials are not committed.

**Verification:**

- [ ] `npm run lint`
- [ ] `npm run prettier`
- [ ] `npm run build`
- [ ] `npm run test:unit`
- [ ] `npm run test:e2e`
- [ ] Inspect the pull request's Test Deployment run.

**Dependencies:** `ci-validation`  
**Files likely touched:**

- `docs/agent-tooling/client-inventory.md`
- `spec/`
- `tasks/`

**Estimated scope:** Small
