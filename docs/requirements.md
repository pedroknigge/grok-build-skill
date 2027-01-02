# Requirements

> Hub: [AGENTS.md](../AGENTS.md) · Architecture: [architecture.md](./architecture.md)

**Last updated:** 2027-01-01  
Inferred from **code** (installer, scripts, skill files). Evidence column is the authority.

| ID | Requirement | Evidence | Feature pack |
|----|-------------|----------|--------------|
| RF-001 | Skill metadata is 3.x with required frontmatter keys | `scripts/validate-skill.sh` | [grok-build-skill](./features/grok-build-skill/README.md) |
| RF-002 | Entrypoint contains When to use, Native Grok, Breaking changes, Preflight, Headless usage, Quick reference | `scripts/validate-skill.sh` | grok-build-skill |
| RF-003 | Entrypoint documents CLI 1.0.48, `streaming-messages-json`, `--include-partial-messages`, `grok doctor`, fallback `grok-4.7`, still-available `grok-4.7-build-fast` / `grok-4.6` / `grok-4.5`, `--restore-code`, and that `--worktree` creates a git worktree | `scripts/validate-skill.sh` | grok-build-skill |
| RF-004 | Six references exist: `flags-1.0.md`, `output-formats.md`, `sessions-and-resume.md`, `failure-modes.md`, `quality-without-best-of-n.md`, `prompt-templates.md` | `install.sh` `REFERENCE_FILES`; `validate-skill.sh` | grok-build-skill |
| RF-005 | Operational recipes must not pass `--best-of-n`, `--self-verify`, or `grok … --check` | `validate-skill.sh` `fail_operational_dead_flags` | grok-build-skill |
| RF-006 | No nickname `-s` examples (`img-session`, `feat-123`, `feat-xyz`); create uses UUID | `validate-skill.sh` | grok-build-skill |
| RF-007 | Primary model fallback is not `echo grok-build` | `validate-skill.sh` | grok-build-skill |
| RF-008 | Installer writes one real copy to `~/.agents/skills/grok-build`, a Claude adapter when needed, and embeds SKILL into Codex `AGENTS.md` | `install.sh` · `skill-place.sh` | [installer](./features/installer/README.md) |
| RF-009 | Project-local dest is `.agents/skills/grok-build` via `--project` | `install.sh` | installer |
| RF-010 | `curl \| bash` must not treat CWD as skill root; `GROK_BUILD_SKILL_ROOT` / on-disk script only | `install.sh` `resolve_skill_root` | installer |
| RF-011 | Missing or empty shipped reference after install is a hard fail | `install.sh` `require_references` | installer |
| RF-012 | Re-install is idempotent (Codex BEGIN/END count stays 1); uninstall removes canonical, adapter, and owned legacy copies | `scripts/install-smoke.sh` | installer |
| RF-013 | Smoke test never writes the real `$HOME` | `scripts/install-smoke.sh` `FAKE_HOME` | [validation-ci](./features/validation-ci/README.md) |
| RF-014 | `SHA256SUMS` covers `install.sh`, `skill-place.sh`, `SKILL.md`, and the six references | `SHA256SUMS`; CI step | installer |
| RF-015 | CI runs validate, checksum verify, smoke, optional live sync | `.github/workflows/ci.yml` | validation-ci |
| RF-016 | Optional live sync exits 0 if `grok` is absent; fails if dead flags reappear in `--help` or required live flags disappear | `scripts/sync-check-cli.sh` | validation-ci |
| RF-017 | AGY loads the canonical `.agents/skills` copy; installer never writes `~/.gemini/.../skills` or `~/.agy/skills` | `install.sh`; `scripts/install-smoke.sh` | installer |
| RF-018 | fx loads `~/.agents/skills/grok-build`; installer never writes `~/.fx/skills`; `--fx` is a no-op | `install.sh`; `scripts/install-smoke.sh` | installer |
| RF-019 | `doctor` lists duplicates; `doctor --fix` moves owned leftovers to `.agents/.skill-trash/` | `install.sh doctor`; smoke E2E | installer |

## NFR

| ID | Requirement | Evidence |
|----|-------------|----------|
| NFR-001 | Entrypoint stays slim (≤220 lines) | `SKILL.md` line count; [PUBLISH.md](../PUBLISH.md) |
| NFR-002 | MIT license | `LICENSE` |
| NFR-003 | Publish stages explicit paths (no `git add .`) | [PUBLISH.md](../PUBLISH.md) |

## Doc debt

None for the rows above after the 2026-08-30 audit patch. Low-priority grok subcommands are intentionally **not** RF-tracked (see architecture non-goals).
