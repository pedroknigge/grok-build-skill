# Feature: Installer

> Hub: [AGENTS.md](../../../AGENTS.md)  
> Related: [Architecture](../../architecture.md) · [PUBLISH.md](../../../PUBLISH.md) · [ADR-0005](../../decisions/0005-skill-install-contract-v1.md)

**Status:** Real  
**Slug:** `installer`  
**Last updated:** 2027-01-02

## Purpose

Place one real copy of the skill at `.agents/skills/grok-build`, add a Claude adapter when needed, embed Codex `AGENTS.md`, and clean owned legacy copies. `curl | bash` must not treat CWD as a skill root.

## Canonical authority

| Topic | Authority | This pack's role |
|-------|-----------|------------------|
| Behavior | [`install.sh`](../../../install.sh) · [`skill-place.sh`](../../../skill-place.sh) | Entry |
| Consumer steps | [`README.md`](../../../README.md) · [`PUBLISH.md`](../../../PUBLISH.md) | Link |
| Destinations decision | [ADR-0005](../../decisions/0005-skill-install-contract-v1.md) | Link |

## Users & success

- **Primary users:** Humans running `./install.sh` or the curl one-liner
- **Success metrics:** `./scripts/install-smoke.sh` green; one canonical folder after install
- **Out of scope:** Installing the `grok` binary; `grok login`

## Acceptance criteria

- [x] Canonical real copy at `~/.agents/skills/grok-build` (project: `.agents/skills/grok-build`)
- [x] Claude adapter symlink when Claude is present; skip if `.claude/skills` resolves to `.agents/skills`
- [x] Does **not** write `~/.fx/skills`, `~/.grok/skills`, `~/.gemini/.../skills`, or `~/.codex/skills/grok-build`
- [x] `--fx` is a no-op that prints that fx reads `.agents/skills`
- [x] `--uninstall` removes canonical, adapter, and owned legacy copies; second uninstall reports nothing to remove
- [x] `doctor` dry-run; `doctor --fix` moves owned leftovers to `.agents/.skill-trash/`
- [x] Hard-fail if any of the six references is missing
- [x] `GROK_BUILD_SKILL_ROOT` / on-disk script for local tree; else `REPO_RAW`

## Public surface

| Kind | Surface | Notes |
|------|---------|-------|
| CLI | `./install.sh` | `--global` (default), `--project`, `--root PATH`, `--uninstall`, `--fx` (no-op) |
| CLI | `./install.sh doctor` | `--fix`, `--json`, `--global`, `--project`, `--root PATH` |
| Env | `GROK_BUILD_SKILL_ROOT`, `GROK_BUILD_SKILL_RAW` | Root override / remote base |
| Files | `SHA256SUMS` | Covers installer, `skill-place.sh`, skill files |

## How it works

`install.sh` stages `SKILL.md` + six references, then `skill-place.sh install` writes the canonical tree, creates the Claude adapter, and moves owned legacy copies to trash. Codex: `strip_block` then append BEGIN/END around `fetch_skill_stdout`. `--fx` prints a notice and does not write `.fx/skills`.

```mermaid
flowchart TD
  Start[install.sh] --> Root{resolve_skill_root?}
  Root -->|yes| Local[stage SKILL + six refs]
  Root -->|no| Remote[curl REPO_RAW]
  Local --> Place[skill-place install]
  Remote --> Place
  Place --> Canon[".agents/skills/grok-build"]
  Place --> Adapter[".claude/skills adapter"]
  Place --> Trash[legacy cleanup]
```

## Edge cases & risks

- Piped `bash` with `$0=bash` must not pick a random CWD `skills/` tree.
- `doctor --fix` moves; it does not delete. Restore from `.agents/.skill-trash/`.
- Foreign folders with the same directory name are never touched.

## Related docs

- Skill: [../grok-build-skill/README.md](../grok-build-skill/README.md)
- Smoke: [../validation-ci/README.md](../validation-ci/README.md)
