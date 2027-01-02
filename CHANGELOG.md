# Changelog

## Unreleased — 2027-01-02

### Skill install contract v1

- `install.sh` writes one real copy to `~/.agents/skills/grok-build` (project: `--project` → `.agents/skills/grok-build`).
- Claude Code gets a symlink adapter. `--fx` is a no-op: fx reads `.agents/skills`.
- Legacy copies (`~/.claude/skills`, `~/.grok/skills`, AGY `.gemini` roots, `~/.fx/skills`, project `.grok/skills`) are moved to `.agents/.skill-trash/` on install/upgrade.
- Added vendored `skill-place.sh` and `./install.sh doctor [--fix] [--json]`.
- Smoke tests cover the contract E2E on a temp HOME.

## Unreleased — 2027-01-01

### Vercel fx install host

- `install.sh` copies the full skill directory to `~/.fx/skills/grok-build/` when `fx` is on PATH or `~/.fx` exists, or when `--fx` is passed. The destination is a real copy; fx 0.0.21 does not follow symlinks in `~/.fx/skills/`.
- `--uninstall` removes the fx copy. Grok remains the CLI being driven; fx is an additional host.
- Installer smoke covers first install, reinstall, real-copy (symlink replacement), explicit `--fx`, and uninstall under `FAKE_HOME`.
- Docs now describe seven installer destinations.

## v3.3 — 2026-10-01

### Grok Build CLI 1.0.48

Accuracy bump against live `grok 1.0.48 (b94d5072c95f) [alpha]` (`grok --version`, `grok models`, `grok --help`, completions, `grok <cmd> --help`, and `~/.grok/docs/user-guide/14-headless-mode.md`).

- Fallback string is **`grok-4.7`** (`Default model` from `grok models`). Still available: **`grok-4.7-build-fast`**, **`grok-4.6`**, **`grok-4.5`**. Effort stays the canonical list; a model accepts only advertised levels.
- **`--worktree` creates a git worktree** from the current checkout, including under `-p`. Dirty changes are included. A subdirectory launch lands in that same relative directory. **`--ref` / `--worktree-ref`** is a clean checkout. **`-r` resumes into the new worktree.** Not combinable with **`--fork-session`**.
- Resume matches live help: current-directory titles are case-insensitive; UUID-shaped values are always IDs; a sole renamed title wins; other duplicate titles fail as ambiguous. `--load` remains an alias of `--resume`. `--restore-code` still requires `--resume`; remote code restore still requires `--worktree`.
- Headless additions at the existing depth: `grok usage`, `grok worktree create`, and `grok agent` modes `headless`, `serve`, and `leader` in addition to `stdio`. `share` and `workspace` still answer `grok <cmd> --help` and stay off the recipe list. `grok clone` help on this build does not list `--cone`.
- Dead `-p` flags stay dead: `--best-of-n`, `--self-verify`; `--check` is only `grok update --check`.
- Installer banner **v3.3 / CLI 1.0.48 / default grok-4.7**. Validators reject the old worktree sentence and a `grok-4.6` fallback.

## v3.2 — 2026-08-30

### Native Antigravity / AGY packaging

- Added global skill installs at `~/.gemini/config/skills/grok-build/` and `~/.gemini/antigravity-cli/skills/grok-build/` when `agy` is on PATH or the corresponding Gemini config root exists.
- AGY receives the complete skill directory (`SKILL.md` + all six references); reinstall overwrites idempotently and `--uninstall` removes both exact children. The installer never creates `~/.agy/skills`.
- Installer smoke coverage now verifies first install, reinstall, complete references, uninstall, and absence of `.agy` for both AGY destinations under `FAKE_HOME`.
- Documented AGY slash-command and semantic discovery, bumped skill metadata/install banners to 3.2, and retained the Grok Build CLI 1.0.13+ contract unchanged.

## v3.1 — 2026-08-30

### Docs audit (code match)

- Project hub [`AGENTS.md`](./AGENTS.md) + `docs/` (vision, architecture, requirements, roadmap, feature packs, living-claims matrix) inferred from this tree — **code wins**.
- README compatibility/manual paths now list all **four** installer destinations; project-local trigger is `.git` **or** `.grok/config.toml`.
- `references/flags-1.0.md`: `--no-auto-update` is live but omitted from default `grok --help` (completions), same as the other hidden flags.

### Skill 3.1 / Grok Build CLI 1.0.13+

Accuracy bump against live `grok 1.0.13` (`grok --version`, `grok models`, `grok doctor`, completions, local `~/.grok/docs/user-guide/`). Skill stays **3.x**. Slim `SKILL.md` entrypoint + the same **six** references (`flags-1.0.md`, `output-formats.md`, `sessions-and-resume.md`, `failure-modes.md`, `quality-without-best-of-n.md`, `prompt-templates.md`).

**Models**
- Discovery still first via `grok models`. Fallback string is **`grok-4.6`** (live default). **`grok-4.5` remains available.**
- grok-4.6 extra effort: **`xhigh`**. Canonical effort list: `none | minimal | low | medium | high | xhigh | max` (a model only accepts advertised levels).

**Headless surface (tables in `references/flags-1.0.md`; SKILL stays slim)**
- `--memory-flush`, `--background-wait-timeout`, `--load` (alias of `--resume`), `--compaction-mode` (`summary|transcript|segments`, default `segments`) / `--compaction-detail` (`none|minimal|balanced|verbose`, default `verbose`; segments only).
- Prefer **`GROK_MEMORY=0`** to disable memory (`--no-memory` is legacy compat).
- Subcommand pointers: `grok clone`, `grok memory` (not SKILL recipes).
- Dead `-p` flags still dead: `--best-of-n`, `--self-verify`; `--check` is only `grok update --check`.

**Packaging**
- Installer banner/footer **v3.1 / CLI 1.0.13+ / default grok-4.6**. Still four destinations (Claude, Grok user, project-local, Codex `AGENTS.md`). MIT, idempotent. No fifth dest.
- `validate-skill.sh` / `install-smoke.sh` / `sync-check-cli.sh` require **`grok-4.6`** and still require a **`grok-4.5`** mention.
- `PUBLISH.md` retargeted to bump → checksum → push → optional tag (origin `pedroknigge/grok-build-skill` already exists). Tag-pinned `v3.0.0` one-liner does not move until a new tag/release.
- `.orderfield` gitignored.

## v3.0 — 2026-08-09

### Skill 3.0 / Grok Build CLI 1.0.0+

Full contract realignment against live `grok 1.0.0 (stable)`.

**Breaking (vs skill 2.5 / CLI ~0.2.97)**
- **Dead flags:** `--best-of-n`, `--check`, `--self-verify` error on CLI 1.0 — removed from operational recipes. Quality patterns moved to host multi-run + tests + native subagents (`references/quality-without-best-of-n.md`).
- **Worktree:** Documented that headless (`-p`) does **not** create a worktree from `--worktree`. Isolation via host `git worktree` + `--cwd`, or interactive/agent worktrees; remote code restore uses `--restore-code --worktree`.
- **Default model:** Discovery fallback is **`grok-4.5`** (not `grok-build`).
- **Resume / restore:** Resume by ID or title (scripts prefer UUID). `--restore-code` requires `--resume`; remote needs `--worktree` for code.
- **Output formats:** Documented all four — `plain`, `json`, `streaming-json`, **`streaming-messages-json`** — plus **`--include-partial-messages`**. `stopReason` snake_case (`end_turn`).

**Content / layout**
- Progressive modular skill: slim `SKILL.md` entrypoint (≤220 lines) + `skills/grok-build/references/` (`flags-1.0.md`, `output-formats.md`, `sessions-and-resume.md`, `failure-modes.md`, `quality-without-best-of-n.md`, `prompt-templates.md`).
- Auth matrix: `grok login` / `--oauth` / `--device-auth`; invalid API key note; prefer session token.
- Preflight: version ≥1.0, `grok doctor`, `inspect`, `models`.
- Advanced (brief): `grok mcp list|enable|disable|doctor`, workflows enabled-by-default, `grok export`, `grok sessions search|delete`, env `GROK_SANDBOX`, `GROK_DISABLE_AUTOUPDATER`, `GROK_EXTRA_CA_BUNDLE`.

**Packaging / CI**
- Installer v3.0 installs full skill directory (SKILL.md + references/) for Claude/Grok/project; Codex embeds main SKILL.md + references note.
- `scripts/validate-skill.sh` contract-aware (3.x, required 1.0 concepts, fail on dead-flag teaching / nickname sessions / `echo grok-build` fallback).
- Optional `scripts/sync-check-cli.sh` compares live `grok --help` when available.
- `scripts/install-smoke.sh` **always** uses FAKE_HOME first; asserts Codex non-duplication and clean uninstall.
- GitHub Actions `.github/workflows/ci.yml` (validate + smoke).
- `SHA256SUMS` for install.sh + skill entrypoint + references; README integrity notes.

## v2.5 — 2026-07-12

### Aligned with Grok Build ~0.2.97 / 0.2.98

Content update driven by the official [Grok Build changelog](https://x.ai/build/changelog), live `grok --help`, and local `~/.grok/docs/user-guide/14-headless-mode.md`.

**Accuracy fixes**
- **Session IDs:** Removed invalid nickname examples (`-s img-session`, `-s feat-123`). `-s/--session-id` must be a **new UUID**; multi-turn uses `-r` / `-c` (with optional `--fork-session`).
- Prefer `--always-approve` as the primary auto-approve flag (what `grok --help` lists); keep `--yolo` only as a docs alias note.

**New / expanded headless surface**
- Documented `--best-of-n`, `--worktree` / `--worktree-ref`, `--check` / `--self-verify`, `--prompt-file` / `--prompt-json`, `--verbatim`, `--agent` / `--agents`, `--system-prompt-override`, `--disable-web-search`, `--no-plan` / `--no-subagents` / `--no-memory` / `--experimental-memory`, `--restore-code`.
- Permission modes list: `default | acceptEdits | auto | dontAsk | bypassPermissions | plan`.
- Copy-paste patterns for **isolated worktree** refactors and **best-of-n + check** quality one-shots.
- Brief `grok worktree list|rm|gc` cleanup pointer.

**JSON spend / usage (0.2.97)**
- Documented `text`, `sessionId`, `num_turns`, `usage`, `modelUsage`, `total_cost_usd`, `total_cost_usd_ticks`.
- Token field policy (uncached `input_tokens` vs cache reads) and partial flags (`cost_is_partial`, `usage_is_incomplete`).
- Prefer `jq -r '.text'` for single objects; keep `jq -s 'last'` as noisy-stream fallback.

**Lifecycle & interrupts**
- Headless waits for background tasks/subagents on normal exit, then **kills** model-started background tasks (no leak) — hosts must not rely on post-exit bg work.
- SIGINT **130** / SIGTERM **143** vs error **1**, plus resume guidance.
- Stdin is not the prompt; use `--prompt-file` or command substitution.
- Env: `GROK_DISABLE_AUTOUPDATER`, `GROK_SANDBOX`.

**Slash commands**
- Added headless-relevant `/code-review`, `/goal`, `/effort` (flag preferred for one-shots).

**Repo hygiene**
- Bumped metadata to `2.5` / `2026-07-12`.
- README table rows + installer version banner.
- `scripts/validate-skill.sh` asserts `best-of-n`, worktree, session UUID, and usage/cost concepts.

## v2.4.1 — 2026-07-08

### Documentation language
- Translated all public documentation and examples to English.
- Converted the Spanish auditor prompt template to a full English version.
- Cleaned remaining Spanish phrases from CHANGELOG.md.

## v2.4 — 2026-07-08

### Evolution with Grok Build (post 0.2.x)
- Updated for current Grok Build realities (from official docs + local `~/.grok/docs/user-guide/` + changelog):
  - **Auth scope**: Explicitly scoped to users who have **already installed Grok Build and run `grok login`**. 
  - Now includes clear first-time setup steps (install → `grok login` → verify) when the user is not yet logged in.
  - The skill still strongly assumes logged-in usage and does **not** promote `XAI_API_KEY`.
  - Improved failure mode guidance for the "not logged in" case.
  - **Flags**: Expanded table with `--json-schema`, `--allow`/`--deny` (with syntax examples), `--sandbox`, `--rules`, `--fork-session`, `--no-auto-update`, `--check`/`--self-verify`, updated effort levels (`none`...`max`).
  - **Permissions & safety**: Promoted modern narrow `--allow`/`--deny` patterns + hooks over blanket `--yolo`. Updated noise reduction section.
  - **Headless improvements**: Note that runs now wait for background tasks/subagents. Added guidance on `--json-schema` for machine-readable structured output.
  - **Discovery & inspection**: Stronger emphasis on `grok models` + `grok inspect` as mandatory first step.
  - Refreshed failure modes, quick reference, recommended patterns, and sources.
- **High priority recommendations implemented**:
  - Added `scripts/validate-skill.sh` (frontmatter + core section + concept sanity checks).
  - Added `scripts/install-smoke.sh` (idempotency + uninstall verification using fake HOME + project context).
- **Medium priority**:
  - Added explicit pre-flight verification patterns (`grok inspect`, `grok models`, `git status`) and compatibility notes throughout.
  - New validation + smoke test scripts serve as living documentation of expected structure.
- Bumped version to 2.4, updated frontmatter and all references.
- Minor cleanups for accuracy with 2026-07 Grok Build.

## v2.3 — 2026-06-15

### Noise, hook spam, and long-running delegation robustness (second round of real Codex feedback)
- Added a full new subsection **"Reducing environment noise, hook spam, and extracting only the final report"** right after the main recommended pattern.
- Documented the exact problem reported: even with `--output-format json`, the delegated `grok` process emits large volumes of hook traces ("hooks fallidos del entorno Grok"), plugin/MCP warnings, permission banners, and environment diagnostics. These accumulate over minutes on broad tasks (e.g. full-project error audits), making the caller think the process is stuck or hanging.
- Practical, copy-pasteable mitigations that directly address the trace:
  - `2>/dev/null` (most spam is on stderr)
  - `| jq -s 'last'` to reliably extract only the final report object even if the stream is chatty
  - Streaming-json + `jq` filter + `tail -1` for very long runs
  - Extremely strict instructions *inside the prompt* the delegated grok receives ("emit NOTHING except the exact final structured report at the very end")
  - Aggressive `--tools` allowlist + `--disallowed-tools` for read-only audits to reduce hook firings
  - Caller-side: `--max-turns`, `timeout`, capture-to-file + extract, or kill the process once the final JSON has been seen (exactly the strategy of limiting extraction to the final available report or killing the process to avoid hanging)
- Updated the recommended pattern for heavy/long work to include the above.
- Added a new dedicated row in the Failure modes table for this symptom, with pointer back to the noise-reduction section.
- Enhanced the Quick reference card with:
  - A noise-filtered streaming example
  - A complete "heavy repo audit" example using the new techniques
- Minor cleanups to surrounding advice (JSON preference, long-running notes).
- This iteration makes the skill much more reliable when Codex (or similar agents) are asked to "delegate the analysis to Grok" via the skill.

Additional lessons captured from the full trace:
- The delegated process eventually terminated and produced a *useful* report, but only after many minutes of repeated hook warnings. The caller (Codex) wisely ran parallel local verification (`npm run typecheck` / `lint` / `test` / `check:schema`) instead of blocking.
- Even after receiving the report, the host still had to manually cross-check specific `file:line` claims against the real source and re-run builds to distinguish real bugs from inferences or "ruido del reporte".
- Added an "After you receive the report (verification is your job)" subsection + a complete, battle-tested "read-only auditor" prompt template (in Spanish/English adaptable) that matches the style that actually worked in the reported session.
- Documented the hybrid pattern that emerged: fire fast local checks in parallel + delegate to grok with strict constraints + extract final JSON defensively + always validate grok's findings with local tools and project commands.

## v2.2 — 2026-06-15

### Model discovery & robustness (real-world feedback from Codex usage)
- **Root cause from production use:** Codex (and similar agents) copy-pasted the "recommended invocation" example which hard-coded `--model grok-build-0.1`. In the user's environment the CLI only exposed the model as `grok-build` (listed via `grok models`). The first delegation attempt failed before any work started.
- **Fix:** 
  - Changed primary examples and guidance throughout `SKILL.md` to use `grok-build` as the documented coding model.
  - Added prominent **"Discovering the exact model name first"** section + pre-flight commands (`grok models`, `grok inspect`, `grok --version`, `git status`).
  - Added a small robust discovery one-liner for scripts/other agents:
    `MODEL=$(grok models 2>/dev/null | head -1 | awk '{print $1}' || echo grok-build)`
  - Updated the flags table, recommended pattern block, coding agent examples, custom models section, failure modes table, and Quick reference card.
  - Kept `grok-build-0.1` only as a historical example in explanations and as a trigger word for skill activation (backward compatibility).
- Also lightly updated README.md table and bullet to reflect the discovery requirement.
- This directly addresses the trace the user shared where Codex had to manually run `grok models` and re-launch.

## v2.1 — 2026-06-15

### Major content updates (SKILL.md + README)
- **Prominent "Native Grok vs CLI Delegation" guidance** added early in the skill. Clearly explains when to prefer direct tools (`image_gen`, `image_to_video`, `spawn_subagent`, `todo_write`, `enter_plan_mode`/`exit_plan_mode`, `search_tool` + `use_tool` for MCPs, background+monitor, etc.) versus delegating via the `grok` CLI binary.
- Prerequisites dramatically simplified per usage: the skill now **assumes `grok` is installed and `grok login` has been performed**. Only a clear warning remains about cached-token-only mode (no `XAI_API_KEY` support).
- Updated headless flags table with current options: `--yolo`, `--permission-mode`, `--tools`/`--disallowed-tools`, `--effort`, `--max-turns`.
- New dedicated sections:
  - MCP Servers (mandatory `search_tool` first → `use_tool` pattern).
  - Subagents, Plan Mode, Background Tasks & Todo Tracking (orchestration primitives).
- Refreshed slash commands, output formats, ACP, Skills/plugins/hooks (with modern discovery and frontmatter notes), and Failure modes (aligned with current permissions model, fast paths, and MCP gotchas).
- Expanded Quick reference card now shows both CLI delegation examples **and** native Grok tool patterns side-by-side.
- Richer `SKILL.md` frontmatter (`when-to-use`, `allowed-tools`, `argument-hint`, `metadata.version`, etc.).
- README tables, intro, "What the skill teaches", prerequisites, contributing, and sources all updated to reflect native + delegation reality and local user-guide docs.

### Installer (`install.sh`)
- Added support for **project-local** installation into `.grok/skills/grok-build/SKILL.md` when run inside a git repository (in addition to user `~/.grok/skills/`).
- Simplified messaging (assumes grok + login already done).
- Version comments and final tips updated. Still fully idempotent + `--uninstall` support.

### Other
- CHANGELOG, README, and sources now reference both official x.ai docs and the local `~/.grok/docs/user-guide/` files (skills, MCPs, subagents, plan-mode, headless, permissions, background tasks).
- Minor hygiene and accuracy improvements while preserving the project's minimal, high-signal character.

## v2.0.0 — 2026-05-30

### Installer
- **Idempotent re-runs.** Running `install.sh` again now safely updates instead of duplicating. Claude Code & Grok files are overwritten; the Codex `AGENTS.md` block is replaced in place using `BEGIN / END grok-build skill` markers.
- **New: `--uninstall` flag.** Removes the skill from every detected agent and restores the original `AGENTS.md` for Codex (content outside the markers is preserved).
- Friendlier output: per-agent status lines, a tip footer, and a clean uninstall summary.

### Skill (`SKILL.md`)
- **Auth flow clarified.** The skill now assumes the user has run `grok login` (cached token) and explicitly states that `XAI_API_KEY` is not used.
- ACP example updated to authenticate with `cached_token`.
- Failure-mode table updated to point at `grok login` instead of API-key env vars.

### README
- Documented idempotency and the `--uninstall` path.
- Prerequisites rewritten around `grok login`.

## v1.0.0 — 2026-05-30

Initial release.

- `SKILL.md` covering headless `grok` usage, slash commands (`/imagine`, `/imagine-video`), output formats, ACP, custom models, and failure modes.
- One-shot installer detecting Claude Code, Grok Build, and Codex.
- MIT license.
