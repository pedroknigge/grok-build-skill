# ADR-0004: Vercel fx as an install host

**Status:** Superseded by [ADR-0005](./0005-skill-install-contract-v1.md)
**Date:** 2027-01-01
**Tags:** architecture, distribution, fx

## Context / Problem

Vercel fx 0.0.21 discovers Agent Skills from `~/.fx/skills/` and `~/.agents/skills/` (plus the matching project roots). It no longer loads `~/.claude/skills`, `~/.codex/skills`, or `~/.grok/skills`. fx also does not follow symbolic links in `~/.fx/skills/`. The six-destination installer therefore left fx with no readable copy of grok-build.

Grok remains the CLI this skill teaches hosts to drive. fx is an additional host.

## Decision

When `fx` is on PATH or `$HOME/.fx` exists, or when the operator passes `--fx`, `install.sh` copies the complete `skills/grok-build/` directory into `$HOME/.fx/skills/grok-build/` as a real directory. Reinstall overwrites that copy. `--uninstall` removes it. The installer never writes a symlink at that path; if a symlink is already there, install replaces it with a real copy.

The existing six destinations remain unchanged, so the installer now has seven destinations in total. Invoke the skill in fx with `$grok-build`.

## Consequences

**Positive:** fx 0.0.21 can load the same `SKILL.md` and six references as other directory-based hosts.
**Negative / Risks:** A second user-level copy must stay in sync; smoke tests assert a real copy and uninstall.
**Neutral:** Project-local `.fx/skills/` and the shared `~/.agents/skills/` root are outside this global installer change.

## Links

- Prior destination count: [ADR-0003](./0003-native-agy-destinations.md)
- Architecture: [../architecture.md](../architecture.md)
- Feature: [../features/installer/README.md](../features/installer/README.md)
- Publish: [../../PUBLISH.md](../../PUBLISH.md)
- fx skills: https://fx.sh/docs/capabilities/skills
- Superseding decision: [ADR-0005](./0005-skill-install-contract-v1.md)
