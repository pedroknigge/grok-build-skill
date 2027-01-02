# ADR-0005: Unified skill install contract v1

**Status:** Accepted
**Date:** 2027-01-02
**Tags:** architecture, distribution, installer

## Context / Problem

The installer wrote a real copy of `grok-build` into each detected host folder (Claude, Grok, two AGY roots, project `.grok/skills`, and `~/.fx/skills`). Hosts that now read `~/.agents/skills` then saw duplicates. fx treats two skills with the same name as a collision (`$name` loads neither). Claude Code still does not read `.agents/skills`.

## Decision

Vendor [`skill-place.sh`](../../skill-place.sh) (skill install contract v1) with four verbs: `install`, `cleanup_legacy`, `doctor`, `uninstall`.

- One real copy: `~/.agents/skills/grok-build` (project: `<project>/.agents/skills/grok-build`).
- Claude Code gets a symlink adapter `~/.claude/skills/grok-build` → `../../.agents/skills/grok-build` when Claude is present or an adapter/copy already exists. Skip the adapter if `~/.claude/skills` resolves to `~/.agents/skills`.
- Do not write `~/.fx/skills`, `.gemini/*`, `.grok/skills`, or other harness folders.
- `--fx` is a no-op that prints that fx reads `.agents/skills`.
- Codex keeps one `~/.codex/AGENTS.md` block.
- Install ends with legacy cleanup for `grok-build` only. `doctor` lists findings; `doctor --fix` moves owned leftovers to `.agents/.skill-trash/`.
- Deep-module tradeoff (Ousterhout): the module hides roots, ownership, trash, junctions, and the double-load table behind four verbs. The cost is a vendored copy that can drift, closed by the header (`contract` + body SHA-256) and the conformance E2E in `scripts/install-smoke.sh`.

Grok Build TUI project scope: a live `grok 1.0.122` run with `--trust inspect` listed `<project>/.agents/skills/grok-build`. No `.grok/skills` adapter was added.

## Consequences

**Positive:** One tree to update; fx and other `.agents/skills` hosts share it; upgrades move legacy copies instead of deleting them.
**Negative / Risks:** Claude depends on the adapter symlink (Windows: junction, then symlink, then documented `adapter-copy`). Project Grok discovery still requires a trusted folder.
**Neutral:** Codex remains embed-only.

## Links

- Supersedes: [ADR-0003](./0003-native-agy-destinations.md) · [ADR-0004](./0004-fx-install-host.md)
- Architecture: [../architecture.md](../architecture.md)
- Feature: [../features/installer/README.md](../features/installer/README.md)
