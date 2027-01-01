# Feature: Installer

> Hub: [AGENTS.md](../../../AGENTS.md)  
> Related: [Architecture](../../architecture.md) · [PUBLISH.md](../../../PUBLISH.md)

**Status:** Real  
**Slug:** `installer`  
**Last updated:** 2027-01-01

## Purpose

Copy or embed the skill into the hosts this repo supports, idempotently, without using CWD as a skill root when the script is piped to bash.

## Canonical authority

| Topic | Authority | This pack's role |
|-------|-----------|------------------|
| Behavior | [`install.sh`](../../../install.sh) | Entry |
| Consumer steps | [`README.md`](../../../README.md) · [`PUBLISH.md`](../../../PUBLISH.md) | Link |
| Destinations decision | [ADR-0003](../../decisions/0003-native-agy-destinations.md) · [ADR-0004](../../decisions/0004-fx-install-host.md) | Link |

## Users & success

- **Primary users:** Humans running `./install.sh` or the curl one-liner
- **Success metrics:** `./scripts/install-smoke.sh` green; seven dest on a machine that has Claude/Grok/AGY/fx/Codex homes
- **Out of scope:** Installing the `grok` binary; `grok login`

## Acceptance criteria

- [x] Seven destinations (Claude dir, Grok user dir, project-local, two AGY global dirs, fx `~/.fx/skills/grok-build`, Codex `AGENTS.md`)
- [x] AGY uses direct children of `.gemini/config/skills` and `.gemini/antigravity-cli/skills`; never `.agy/skills`
- [x] fx dest is a real directory copy at `~/.fx/skills/grok-build` when `fx` is on PATH or `~/.fx` exists, or when `--fx` is passed; never a symlink
- [x] Does **not** write `~/.codex/skills/grok-build`
- [x] `--uninstall` removes dests; second uninstall reports nothing to remove
- [x] Hard-fail if any of the six references is missing
- [x] `GROK_BUILD_SKILL_ROOT` / on-disk script for local tree; else `REPO_RAW`

## Public surface

| Kind | Surface | Notes |
|------|---------|-------|
| CLI | `./install.sh` | Optional `--uninstall`, `--fx` |
| Env | `GROK_BUILD_SKILL_ROOT`, `GROK_BUILD_SKILL_RAW` | Root override / remote base |
| Files | `SHA256SUMS` | Does not cover README/CHANGELOG/scripts |

## How it works

Detection: `command -v claude|grok|codex` **or** `$HOME/.claude|.grok|.codex`. AGY: `command -v agy` or either corresponding `.gemini` config root. fx: `command -v fx` **or** `$HOME/.fx`, or `--fx`. Project-local: CWD `.git` **or** `.grok/config.toml`. Codex: `strip_block` then append BEGIN/END around `fetch_skill_stdout`. fx receives a real copy because `~/.fx/skills` does not follow symlinks.

```mermaid
flowchart TD
  Start[install.sh] --> Root{resolve_skill_root?}
  Root -->|yes| Local[cp SKILL + six refs]
  Root -->|no| Remote[curl REPO_RAW]
  Local --> Dest[Seven dest]
  Remote --> Dest
```

## Edge cases & risks

- Piped `bash` with `$0=bash` must not pick a random CWD `skills/` tree.
- Running install **inside this git repo** always writes project-local `.grok/skills/` (gitignored).

## Related docs

- Skill: [../grok-build-skill/README.md](../grok-build-skill/README.md)
- Smoke: [../validation-ci/README.md](../validation-ci/README.md)
