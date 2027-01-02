# grok-build skill

Website: [https://pedroknigge.github.io/grok-build-skill/](https://pedroknigge.github.io/grok-build-skill/)

A drop-in **skill** that teaches Claude Code, Grok Build, Antigravity (`agy`), Codex, Vercel fx, or any agent that reads `SKILL.md` files how to drive the [xAI Grok Build CLI](https://docs.x.ai/build/overview) from the terminal in **headless mode** — including `/imagine`, `/imagine-video`, multi-turn sessions, ACP, **and when to prefer native Grok tools** instead of shelling out. Grok remains the CLI being driven; fx is an additional host.

**Skill 3.3** targets **Grok Build CLI 1.0.48** (verified against live `grok 1.0.48 (b94d5072c95f) [alpha]`). Default model **`grok-4.7`**. Still available: **`grok-4.7-build-fast`**, **`grok-4.6`**, **`grok-4.5`**.

Agent hub for this repo: [`AGENTS.md`](./AGENTS.md). On conflict, **code wins**.

Once installed, the host agent learns:

**CLI delegation patterns**
- Generate images/videos via CLI when needed: `grok -p "/imagine ..." --always-approve`
- Delegate coding / refactoring with discovered models (default today: **`grok-4.7`**; **`grok-4.7-build-fast`**, **`grok-4.6`**, and **`grok-4.5`** still available)
- Streaming NDJSON (`streaming-json`, **`streaming-messages-json`** + **`--include-partial-messages`**), **UUID sessions** + resume/title, JSON usage/cost
- Resume + optional **`--restore-code`** (remote needs **`--worktree`**)
- **`--worktree` creates a git worktree** (dirty changes included). **`--ref`** is a clean checkout. Not combinable with **`--fork-session`**

**Quality without dead flags**
- CLI 1.0 **errors** on `--best-of-n`, `--check`, `--self-verify` — skill teaches host multi-run + tests instead

**Plus** clear guidance on native alternatives (subagents, plan mode, MCP `search_tool`+`use_tool`, image tools, etc.).

## Quick install

### Agent prompt (copy-paste)

Paste this into your coding agent:

```
Install the grok-build skill from https://github.com/pedroknigge/grok-build-skill. Clone the repo if needed, run ./install.sh from the repo root, and confirm the skill landed as one real copy at ~/.agents/skills/grok-build. Grok remains the CLI being driven. Claude Code should get a symlink adapter at ~/.claude/skills/grok-build pointing at that copy. Do not write ~/.fx/skills, ~/.grok/skills, or ~/.gemini skill copies: fx and those hosts read ~/.agents/skills. ./install.sh --fx is a no-op. Run ./install.sh doctor and report the destinations that were written.
```

### Linux

```bash
curl -fsSL https://raw.githubusercontent.com/pedroknigge/grok-build-skill/main/install.sh | bash
```

### macOS

```bash
curl -fsSL https://raw.githubusercontent.com/pedroknigge/grok-build-skill/main/install.sh | bash
```

### From a clone (preferred for development / checksum verify)

```bash
git clone https://github.com/pedroknigge/grok-build-skill.git
cd grok-build-skill
./install.sh
# or explicit root: GROK_BUILD_SKILL_ROOT=$PWD ./install.sh
# project scope: ./install.sh --project
```

The installer copies the full `skills/grok-build/` directory (`SKILL.md` + `references/`) to `~/.agents/skills/grok-build`. Claude Code gets a symlink `~/.claude/skills/grok-build` → `../../.agents/skills/grok-build` when `claude` is on PATH or `~/.claude` exists. Hosts that read `.agents/skills` (including Grok Build, Antigravity, Codex skills discovery, Cursor, OpenCode, and Vercel fx) load that one copy. The installer does **not** write `~/.fx/skills`, `~/.grok/skills`, or `~/.gemini/.../skills`. `--fx` prints that fx reads `~/.agents/skills` and writes nothing under `.fx`. It hard-fails if any shipped reference is missing. Local tree is used only when `install.sh` is a real on-disk script whose directory contains `skills/grok-build/SKILL.md`, or when `GROK_BUILD_SKILL_ROOT` is set — `curl | bash` always uses `REPO_RAW` (not CWD) and also fetches `skill-place.sh`.

Project-local install: `./install.sh --project` writes `.agents/skills/grok-build` and, when `.claude` exists, `.claude/skills/grok-build` as a symlink adapter.

**Release note:** the public one-liner and `REPO_RAW` fetches only deliver **this version (skill 3.3)** after this tree is **committed and pushed** to the branch those URLs point at. Until then, use clone + `./install.sh` from this workspace. Tag-pinned `v3.2.0` one-liners will not move until a new tag/release.

**Re-running is safe** — idempotent overwrite of the canonical copy and Claude adapter; owned legacy copies are moved to trash; Codex `AGENTS.md` block is replaced in place (no duplication).

### Doctor

```bash
./install.sh doctor              # dry run; exit 0 clean, 1 findings, 2 usage error
./install.sh doctor --json
./install.sh doctor --fix        # move owned duplicates/legacy/broken links to trash
./install.sh doctor --project    # scan the current project
```

`doctor` writes nothing. `--fix` **moves** (never deletes) owned leftovers into:

- global: `~/.agents/.skill-trash/<YYYYmmdd-HHMMSS>/<root>/grok-build`
- project: `<project>/.agents/.skill-trash/<YYYYmmdd-HHMMSS>/<root>/grok-build`

Restore a moved copy by moving it back from that trash folder to its original path. Foreign folders (different frontmatter `name:`, or no `SKILL.md`) are listed and never touched.

**Uninstall:**

```bash
curl -fsSL https://raw.githubusercontent.com/pedroknigge/grok-build-skill/main/install.sh | bash -s -- --uninstall
# or: ./install.sh --uninstall
```

### Optional integrity check

After clone, verify published checksums:

```bash
shasum -a 256 -c SHA256SUMS
```

`SHA256SUMS` covers `install.sh`, `skill-place.sh`, `skills/grok-build/SKILL.md`, and shipped `references/*`. Prefer **clone + `./install.sh`** over piping unknown scripts when you need auditability.

### Manual paths

```bash
# Canonical copy (hosts that read ~/.agents/skills)
mkdir -p ~/.agents/skills/grok-build
cp -R skills/grok-build/* ~/.agents/skills/grok-build/

# Claude Code adapter only
mkdir -p ~/.claude/skills
ln -sfn ../../.agents/skills/grok-build ~/.claude/skills/grok-build

# Project scope
mkdir -p .agents/skills/grok-build .claude/skills
cp -R skills/grok-build/* .agents/skills/grok-build/
ln -sfn ../../.agents/skills/grok-build .claude/skills/grok-build
```

Codex: the installer embeds `SKILL.md` into `~/.codex/AGENTS.md` between markers (references path noted in the block). It does **not** write `~/.codex/skills/grok-build`.

## What the skill teaches

| Capability | CLI Delegation (1.0) | Native Grok alternative |
|------------|----------------------|-------------------------|
| Image / video | `grok -p "/imagine ..."` | `image_gen`, `image_to_video`, … |
| Repo Q&A / coding | `grok -p "..." --cwd "$REPO" --output-format json` | Direct tools + subagents |
| Structured output | `--json-schema` | Native tool results |
| Usage / cost | `jq '{sessionId, stopReason, total_cost_usd, usage}'` | Host metering |
| Isolation | `--worktree` creates a git worktree (not with `--fork-session`) | Subagent isolation |
| Quality | Host multi-run + tests (no `--best-of-n` / `--check`) | Parallel native subagents |
| Multi-turn | UUID `-s` create; `-r` UUID preferred | Native conversation |
| Resume code | `--resume ID --restore-code` (+ `--worktree` if remote) | N/A |
| Stream partials | `streaming-messages-json` + `--include-partial-messages` | Native streams |

Details live in [`skills/grok-build/SKILL.md`](./skills/grok-build/SKILL.md) (≤220-line entrypoint) and [`skills/grok-build/references/`](./skills/grok-build/references/).

## Prerequisites

- **Grok Build CLI 1.0.48** on PATH (`grok --version`)
- Auth: `grok login` (or `grok login --device-auth` / `--oauth`)

```bash
curl -fsSL https://x.ai/cli/install.sh | bash
grok login
grok doctor
grok inspect
grok models
```

This skill focuses on the logged-in headless flow. `XAI_API_KEY` is only a fallback when no session token is active.

## Compatibility

| Agent | Loads from | Invocation |
| --- | --- | --- |
| Claude Code | `~/.claude/skills/grok-build` (symlink adapter) | `/grok-build` |
| Grok Build (user) | `~/.agents/skills/grok-build/` | `/grok-build` |
| Grok Build (project) | `.agents/skills/grok-build/` (`./install.sh --project`; folder must be trusted) | `/grok-build` |
| Antigravity (`agy`) | `~/.agents/skills/grok-build/` | `/grok-build` + semantic discovery |
| Vercel fx | `~/.agents/skills/grok-build/` | `$grok-build` |
| Codex CLI | `~/.codex/AGENTS.md` (embedded block) | Auto-context |
| Other `SKILL.md` hosts that read `.agents/skills` | `~/.agents/skills/grok-build/` | varies |

## License

MIT — see [`LICENSE`](./LICENSE).

## Contributing

Keep the skill **short, accurate, and high-signal** for CLI **1.0.48**. Agent hub: [`AGENTS.md`](./AGENTS.md). On conflict, **code wins**.

When updating:
- Edit `skills/grok-build/SKILL.md` (entrypoint) and/or `references/*` (six files; no 7th unless flags overflows)
- Do **not** teach `--best-of-n`, `--check`, `--self-verify` as live flags
- Model fallback: **`grok-4.7`**. Keep **`grok-4.7-build-fast`**, **`grok-4.6`**, and **`grok-4.5`** as still available. Never primary `echo grok-build`. A model accepts only advertised effort levels.
- Bump frontmatter `version` / `last-updated` and `CHANGELOG.md`
- If architecture or install destinations change, update `AGENTS.md` and `docs/`
- Run:
  ```bash
  ./scripts/validate-skill.sh
  ./scripts/install-smoke.sh
  ./scripts/sync-check-cli.sh   # optional if grok on PATH
  ```
- Refresh `SHA256SUMS` if `install.sh` or skill files change

### Development helpers

- `./scripts/validate-skill.sh` — 3.x contract (dead flags, required concepts)
- `./scripts/install-smoke.sh` — FAKE_HOME only; contract v1 E2E, idempotency + uninstall
- `./scripts/sync-check-cli.sh` — optional live CLI help comparison

CI (`.github/workflows/ci.yml`) runs validate + install-smoke on push/PR.

## Sources

Prefer local `~/.grok/docs/user-guide/` and live `grok --help` / completions over the public headless-scripting page (it can lag).

- Local: `~/.grok/docs/user-guide/14-headless-mode.md`, `02-authentication.md`, `17-sessions.md`, `26-config-reference.md`, `27-grok-clone.md`
- [Grok Build Overview](https://docs.x.ai/build/overview)
- [Headless & Scripting](https://docs.x.ai/build/cli/headless-scripting)
- [Grok Build Changelog](https://x.ai/build/changelog)
