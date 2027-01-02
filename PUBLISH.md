# How to publish an update

Origin already exists: [pedroknigge/grok-build-skill](https://github.com/pedroknigge/grok-build-skill). This is a **bump → checksum → push → optional tag** recipe, not a first-create bootstrap (`git init` / `gh repo create` / `<your-user>`).

Target surface for consumers: **Grok Build CLI 1.0.48**, skill version **3.3**.

## Gate (must pass before push)

From the repo root:

```bash
./scripts/validate-skill.sh
./scripts/install-smoke.sh
./scripts/sync-check-cli.sh   # if grok on PATH
```

Do **not** publish until validate + install-smoke pass. Do **not** run `./install.sh` against real `$HOME` until origin is updated.

## Bump content

1. Edit `skills/grok-build/SKILL.md` (entrypoint) and/or `references/*` (exactly six files).
2. Keep SKILL.md slim (≤220 lines); new tables go in `references/flags-1.0.md`.
3. Bump frontmatter `version` (stay 3.x) and `last-updated`.
4. Update `CHANGELOG.md`, `README.md`, and installer banners in the same change.
5. Keep the canonical destination `~/.agents/skills/grok-build` and the Claude adapter. Never write `~/.fx/skills`, `~/.grok/skills`, or `~/.gemini/.../skills`. Never `~/.agy/skills`.
6. Model fallback: **`grok-4.7`**. Keep **`grok-4.7-build-fast`**, **`grok-4.6`**, and **`grok-4.5`** mentions (still available) so validators pass.
7. Do not teach `--best-of-n`, `--check`, or `--self-verify` as live `-p` flags.

## Checksums

Regenerate after any change to hashed files (`install.sh`, `SKILL.md`, `references/*`):

```bash
# from repo root
shasum -a 256 install.sh skill-place.sh skills/grok-build/SKILL.md skills/grok-build/references/*.md > SHA256SUMS
```

`SHA256SUMS` does not cover README, CHANGELOG, PUBLISH, scripts, CI, or LICENSE — still commit those when they change. It does cover `skill-place.sh`.

Prefer **clone + checksum** over piping unknown scripts:

```bash
git clone https://github.com/pedroknigge/grok-build-skill.git
cd grok-build-skill
shasum -a 256 -c SHA256SUMS
./install.sh
```

Pipe-to-bash never verifies checksums of `install.sh` itself.

## Stage, commit, push

Stage **explicit paths only**. Do **not** `git add .` (that can leak `.orderfield/` and other local state). `.orderfield/` and `.grok/` are gitignored.

```bash
git add \
  skills/grok-build/SKILL.md \
  skills/grok-build/references/*.md \
  README.md CHANGELOG.md PUBLISH.md AGENTS.md install.sh skill-place.sh \
  scripts/validate-skill.sh scripts/install-smoke.sh scripts/sync-check-cli.sh \
  SHA256SUMS .gitignore \
  docs/
git commit -m "v3.2: Add native AGY skill installation"
git push origin main
```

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

Until that push lands, the curl one-liner still serves whatever is already on `origin/main`. Use clone + `./install.sh` (or `GROK_BUILD_SKILL_ROOT`) from this tree.

## Optional tag / GitHub release

Tag-pinned consumers of **v3.1.0** will **not** move on a `main` push:

```bash
curl -fsSL https://raw.githubusercontent.com/pedroknigge/grok-build-skill/v3.1.0/install.sh | bash
```

Cut a new tag/release (deliver may use **`v3.2.0`**) so those URLs can move:

```bash
git tag v3.2.0
git push origin v3.2.0
gh release create v3.2.0 --title "v3.2.0" --notes "Skill 3.2 adds native AGY discovery and keeps that release's headless contract."
```

Keep the README public one-liner on `main`, not the tag.

## After origin is updated

Run `./install.sh` from this clone (local tree, not curl|bash) so the canonical copy at `~/.agents/skills/grok-build`, the Claude adapter, and Codex `AGENTS.md` refresh. Legacy copies are moved to `~/.agents/.skill-trash/`. The installer does **not** write `~/.codex/skills/grok-build`, `~/.fx/skills/grok-build`, or `~/.agy/skills`.

Verify after that install:

```bash
test -f ~/.agents/skills/grok-build/SKILL.md
test ! -L ~/.agents/skills/grok-build
diff -qr skills/grok-build ~/.agents/skills/grok-build
test -L ~/.claude/skills/grok-build
test ! -e ~/.fx/skills/grok-build
test ! -e ~/.grok/skills/grok-build
test ! -e ~/.agy/skills/grok-build
./install.sh doctor
```

## Website

The public landing page lives in `site/` and is published to GitHub Pages at [https://pedroknigge.github.io/grok-build-skill/](https://pedroknigge.github.io/grok-build-skill/). After `site/` or `tests/test_site.py` changes, run:

```bash
python3 -m unittest tests.test_site
```

`.github/workflows/pages.yml` runs that check on pull requests and deploys from `main` after validation. Enable Pages once in Settings → Pages → Source: GitHub Actions. Do not treat `site/` as part of the installed skill; `install.sh` copies only `skills/grok-build/`.

If this repository is later connected to a Vercel project, Vercel can optionally run the same site-check command as its `buildCommand`, with `site` as the output directory. GitHub Pages remains the documented host. Do not switch hosting or remove the Pages workflow for that optional check.

## Discoverability

- Canonical discovery is `~/.agents/skills/` (project: `.agents/skills/`). Claude reads the adapter at `~/.claude/skills/`.
- Grok Build also reads `~/.agents/skills/` globally. A trusted project lists `.agents/skills/` (`grok --trust inspect`).
- Vercel fx discovers user skills from `~/.fx/skills/` and `~/.agents/skills/`. This installer writes only the `.agents/skills` copy. Invoke with `$grok-build`.
- Re-running the installer (or `grok inspect`) will pick up updates quickly.
