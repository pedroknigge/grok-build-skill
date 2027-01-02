#!/usr/bin/env bash
# install-smoke.sh
# Smoke + skill-install-contract-v1 E2E for install.sh.
# ALWAYS uses FAKE_HOME / temp dirs — never installs into the real $HOME.
#
# Usage: ./scripts/install-smoke.sh
set -euo pipefail

echo "→ Running installer smoke test..."

TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

REPO_ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
INSTALL_SH="$REPO_ROOT/install.sh"
SKILL_NAME="grok-build"

REFERENCE_FILES=(
  "flags-1.0.md"
  "output-formats.md"
  "sessions-and-resume.md"
  "failure-modes.md"
  "quality-without-best-of-n.md"
  "prompt-templates.md"
)

if [[ ! -f "$INSTALL_SH" ]]; then
  echo "ERROR: install.sh not found"
  exit 1
fi
chmod +x "$INSTALL_SH" "$REPO_ROOT/skill-place.sh" 2>/dev/null || true

ORIGINAL_HOME="${HOME:-}"

fail() { echo "FAIL: $*" >&2; exit 1; }

assert_full_skill_dir() {
  local dest_dir="$1"
  local label="$2"
  local ref
  if [[ ! -s "$dest_dir/SKILL.md" ]]; then
    fail "$label missing SKILL.md at $dest_dir"
  fi
  if [[ ! -d "$dest_dir/references" ]]; then
    fail "$label missing references/ at $dest_dir"
  fi
  for ref in "${REFERENCE_FILES[@]}"; do
    if [[ ! -s "$dest_dir/references/$ref" ]]; then
      fail "$label missing or empty references/$ref"
    fi
  done
}

assert_under_tmpdir() {
  local path="$1"
  case "$path" in
    "$TMPDIR"/*) ;;
    *) fail "path escapes TMPDIR: $path" ;;
  esac
}

assert_real_dir() {
  local p="$1"
  [[ -d "$p" && ! -L "$p" ]] || fail "expected real directory: $p"
}

assert_absent() {
  local p="$1"
  if [[ -e "$p" || -L "$p" ]]; then
    fail "expected absent: $p"
  fi
}

seed_skill() {
  local dest="$1" name="$2"
  mkdir -p "$dest"
  cat > "$dest/SKILL.md" <<EOF
---
name: $name
description: seeded $name
---
# $name
EOF
}

copy_owned_legacy() {
  local dest="$1"
  mkdir -p "$dest"
  cp -R "$REPO_ROOT/skills/grok-build/." "$dest/"
}

GLOBAL_ROOTS=(
  ".agents/skills"
  ".claude/skills"
  ".codex/skills"
  ".grok/skills"
  ".cursor/skills"
  ".fx/skills"
  ".opencode/skills"
  ".config/opencode/skills"
  ".qwen/skills"
  ".orca/skills"
  ".gemini/skills"
  ".gemini/config/skills"
  ".gemini/antigravity-cli/skills"
  ".gemini/antigravity/skills"
  ".copilot/skills"
  ".config/devin/skills"
  ".codeium/windsurf/skills"
)

PROJECT_ROOTS=(
  ".agents/skills"
  ".claude/skills"
  ".codex/skills"
  ".grok/skills"
  ".cursor/skills"
  ".fx/skills"
  ".opencode/skills"
  ".qwen/skills"
  ".gemini/skills"
  ".github/skills"
  ".windsurf/skills"
  ".devin/skills"
  ".agent/skills"
)

make_fake_harness_home() {
  local home="$1"
  mkdir -p \
    "$home/.claude" \
    "$home/.codex" \
    "$home/.grok" \
    "$home/.gemini/config" \
    "$home/.gemini/antigravity-cli" \
    "$home/.cursor" \
    "$home/.config/opencode" \
    "$home/.fx" \
    "$home/.qwen" \
    "$home/.orca"
}

assert_clean_layout() {
  local base="$1"
  local scope="$2"
  local canon="$base/.agents/skills/$SKILL_NAME"
  assert_real_dir "$canon"
  assert_full_skill_dir "$canon" "$scope canonical"

  local adapter="$base/.claude/skills/$SKILL_NAME"
  if [[ "$scope" == "global" || -d "$base/.claude" ]]; then
    [[ -L "$adapter" ]] || fail "$scope Claude adapter is not a symlink: $adapter"
    local resolved
    resolved="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$adapter")"
    local canon_real
    canon_real="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$canon")"
    [[ "$resolved" == "$canon_real" ]] || fail "$scope adapter does not resolve to canonical ($resolved vs $canon_real)"
  fi

  local roots=()
  if [[ "$scope" == "global" ]]; then
    roots=("${GLOBAL_ROOTS[@]}")
  else
    roots=("${PROJECT_ROOTS[@]}")
  fi
  local r
  for r in "${roots[@]}"; do
    [[ "$r" == ".agents/skills" ]] && continue
    [[ "$r" == ".claude/skills" ]] && continue
    assert_absent "$base/$r/$SKILL_NAME"
  done
  if [[ -d "$base/.fx/skills" ]]; then
    if find "$base/.fx/skills" -mindepth 1 | grep -q .; then
      fail "nothing should be written under $base/.fx/skills"
    fi
  fi
}

snapshot_tree() {
  local root="$1"
  (cd "$root" && find . -printf '%P %y %l\n' | sort)
}

# ---------------------------------------------------------------------------
# Existing Codex / idempotency / uninstall smoke (updated destinations)
# ---------------------------------------------------------------------------
FAKE_HOME="$TMPDIR/fakehome"
make_fake_harness_home "$FAKE_HOME"
PROJECT="$TMPDIR/project"
mkdir -p "$PROJECT/.git" "$PROJECT/.claude"
cd "$PROJECT"

export HOME="$FAKE_HOME"
unset CLAUDE_CONFIG_DIR CODEX_HOME GROK_HOME FX_HOME OPENCODE_CONFIG_DIR QWEN_HOME 2>/dev/null || true
export GROK_BUILD_SKILL_ROOT="$REPO_ROOT"

echo "→ Installing (first run) with HOME=$FAKE_HOME GROK_BUILD_SKILL_ROOT=$REPO_ROOT"
bash "$INSTALL_SH" --global 2>&1 | tee "$TMPDIR/install1.log"

assert_under_tmpdir "$FAKE_HOME"
assert_under_tmpdir "$PROJECT"
if [[ -n "$ORIGINAL_HOME" && "$HOME" == "$ORIGINAL_HOME" ]]; then
  fail "HOME was not overridden away from original home"
fi

assert_clean_layout "$FAKE_HOME" global
if [[ -e "$FAKE_HOME/.agy" ]]; then
  fail "installer invented unsupported $FAKE_HOME/.agy"
fi

if ! grep -q "BEGIN grok-build skill" "$FAKE_HOME/.codex/AGENTS.md" 2>/dev/null; then
  fail "codex AGENTS.md block not present"
fi

CODEX_FILE="$FAKE_HOME/.codex/AGENTS.md"
for concept in \
  "streaming-messages-json" \
  "include-partial-messages" \
  "grok doctor" \
  "grok-4.7" \
  "grok-4.7-build-fast" \
  "grok-4.6" \
  "grok-4.5" \
  "restore-code" \
  "1.0.48" \
  "creates a git worktree" \
  '${MODEL:-grok-4.7}'
do
  if ! grep -F -q -- "$concept" "$CODEX_FILE"; then
    fail "Codex AGENTS.md missing contract string: $concept"
  fi
done
retired_worktree="does not create a ""worktree"
retired_fallback='${MODEL:-grok-4.'"6}"
if grep -F -q -- "$retired_worktree" "$CODEX_FILE"; then
  fail "Codex AGENTS.md still teaches the retired headless worktree sentence"
fi
if grep -F -q -- "$retired_fallback" "$CODEX_FILE"; then
  fail "Codex AGENTS.md still uses the previous model fallback"
fi
if ! grep -E -q 'NOT valid:.*--best-of-n|--best-of-n.*dead|Dead flags' "$CODEX_FILE"; then
  if ! grep -F -q -- "--best-of-n" "$CODEX_FILE"; then
    fail "Codex AGENTS.md should document --best-of-n as forbidden/dead"
  fi
  if ! grep -Eiq 'dead|NOT valid|do not|error if used|removed' "$CODEX_FILE"; then
    fail "Codex AGENTS.md mentions --best-of-n without dead/forbidden context"
  fi
fi

echo "✓ First install looks good (canonical + adapter + Codex contract)"

BLOCK_COUNT_1="$(grep -c "BEGIN grok-build skill" "$FAKE_HOME/.codex/AGENTS.md" || true)"
if [[ "$BLOCK_COUNT_1" -ne 1 ]]; then
  fail "expected exactly 1 Codex BEGIN marker after first install, got $BLOCK_COUNT_1"
fi

echo "→ Re-running install (idempotency)"
bash "$INSTALL_SH" --global 2>&1 | tee "$TMPDIR/install2.log"

BLOCK_COUNT_2="$(grep -c "BEGIN grok-build skill" "$FAKE_HOME/.codex/AGENTS.md" || true)"
if [[ "$BLOCK_COUNT_2" -ne 1 ]]; then
  fail "Codex block duplicated on reinstall (BEGIN count=$BLOCK_COUNT_2)"
fi
END_COUNT_2="$(grep -c "END grok-build skill" "$FAKE_HOME/.codex/AGENTS.md" || true)"
if [[ "$END_COUNT_2" -ne 1 ]]; then
  fail "Codex END marker count=$END_COUNT_2 (expected 1)"
fi
assert_clean_layout "$FAKE_HOME" global
echo "✓ Idempotent re-run succeeded (Codex block not duplicated)"

echo "→ Uninstalling"
bash "$INSTALL_SH" --uninstall --global 2>&1 | tee "$TMPDIR/uninstall.log"

assert_absent "$FAKE_HOME/.agents/skills/$SKILL_NAME"
assert_absent "$FAKE_HOME/.claude/skills/$SKILL_NAME"
assert_absent "$FAKE_HOME/.grok/skills/$SKILL_NAME"
assert_absent "$FAKE_HOME/.gemini/config/skills/$SKILL_NAME"
assert_absent "$FAKE_HOME/.gemini/antigravity-cli/skills/$SKILL_NAME"
assert_absent "$FAKE_HOME/.fx/skills/$SKILL_NAME"
if grep -q "BEGIN grok-build skill" "$FAKE_HOME/.codex/AGENTS.md" 2>/dev/null; then
  fail "Codex block still present after uninstall"
fi

echo "→ Second uninstall (should be no-op for Codex)"
out="$(bash "$INSTALL_SH" --uninstall --global 2>&1 || true)"
if echo "$out" | grep -q "Removed from Codex"; then
  fail "second uninstall falsely reported Codex removal"
fi
if ! echo "$out" | grep -q "Nothing to remove"; then
  echo "$out"
  fail "expected 'Nothing to remove' on second uninstall"
fi
echo "✓ Uninstall cleaned all targets"

echo "→ Explicit --fx is a no-op"
FX_ONLY_HOME="$TMPDIR/fx-only-home"
FX_ONLY_PROJECT="$TMPDIR/fx-only-project"
mkdir -p "$FX_ONLY_HOME" "$FX_ONLY_PROJECT/.claude"
fx_out="$(
  cd "$FX_ONLY_PROJECT"
  HOME="$FX_ONLY_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --fx --global
)"
echo "$fx_out" | grep -q "fx reads" || fail "--fx should print that fx reads ~/.agents/skills"
assert_real_dir "$FX_ONLY_HOME/.agents/skills/$SKILL_NAME"
assert_absent "$FX_ONLY_HOME/.fx/skills/$SKILL_NAME"
echo "✓ --fx no-op succeeded"

# ---------------------------------------------------------------------------
# Contract E2E
# ---------------------------------------------------------------------------
echo ""
echo "======== E2E 1: clean global install ========"
E2E1_HOME="$TMPDIR/e2e1-home"
E2E1_PROJ="$TMPDIR/e2e1-proj"
make_fake_harness_home "$E2E1_HOME"
mkdir -p "$E2E1_PROJ"
(
  cd "$E2E1_PROJ"
  HOME="$E2E1_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --global
) | tee "$TMPDIR/e2e1.log"
assert_clean_layout "$E2E1_HOME" global
echo "✓ E2E 1 passed"

echo ""
echo "======== E2E 2: upgrade from legacy ========"
E2E2_HOME="$TMPDIR/e2e2-home"
E2E2_PROJ="$TMPDIR/e2e2-proj"
make_fake_harness_home "$E2E2_HOME"
mkdir -p "$E2E2_PROJ"
# Legacy layout for this repo
copy_owned_legacy "$E2E2_HOME/.claude/skills/$SKILL_NAME"
copy_owned_legacy "$E2E2_HOME/.grok/skills/$SKILL_NAME"
copy_owned_legacy "$E2E2_HOME/.gemini/config/skills/$SKILL_NAME"
copy_owned_legacy "$E2E2_HOME/.gemini/antigravity-cli/skills/$SKILL_NAME"
copy_owned_legacy "$E2E2_HOME/.fx/skills/$SKILL_NAME"
copy_owned_legacy "$E2E2_PROJ/.grok/skills/$SKILL_NAME"
# Foreign folder with same folder name but different frontmatter name
seed_skill "$E2E2_HOME/.cursor/skills/$SKILL_NAME" "not-grok-build"
# Unrelated skill
seed_skill "$E2E2_HOME/.agents/skills/other-skill" "other-skill"
(
  cd "$E2E2_PROJ"
  HOME="$E2E2_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --global
) | tee "$TMPDIR/e2e2.log"
assert_real_dir "$E2E2_HOME/.agents/skills/$SKILL_NAME"
assert_full_skill_dir "$E2E2_HOME/.agents/skills/$SKILL_NAME" "e2e2 canonical"
[[ -L "$E2E2_HOME/.claude/skills/$SKILL_NAME" ]] || fail "e2e2 Claude adapter missing"
[[ -d "$E2E2_HOME/.agents/.skill-trash" ]] || fail "legacy copies were not moved to trash"
[[ -f "$E2E2_HOME/.cursor/skills/$SKILL_NAME/SKILL.md" ]] || fail "foreign folder was touched"
grep -q 'name: not-grok-build' "$E2E2_HOME/.cursor/skills/$SKILL_NAME/SKILL.md" || fail "foreign frontmatter changed"
[[ -f "$E2E2_HOME/.agents/skills/other-skill/SKILL.md" ]] || fail "unrelated skill was touched"
assert_absent "$E2E2_HOME/.grok/skills/$SKILL_NAME"
assert_absent "$E2E2_HOME/.gemini/config/skills/$SKILL_NAME"
assert_absent "$E2E2_HOME/.gemini/antigravity-cli/skills/$SKILL_NAME"
assert_absent "$E2E2_HOME/.fx/skills/$SKILL_NAME"
assert_absent "$E2E2_PROJ/.grok/skills/$SKILL_NAME"
echo "✓ E2E 2 passed"

echo ""
echo "======== E2E 3: doctor before/after ========"
E2E3_HOME="$TMPDIR/e2e3-home"
E2E3_PROJ="$TMPDIR/e2e3-proj"
make_fake_harness_home "$E2E3_HOME"
mkdir -p "$E2E3_PROJ"
copy_owned_legacy "$E2E3_HOME/.claude/skills/$SKILL_NAME"
copy_owned_legacy "$E2E3_HOME/.grok/skills/$SKILL_NAME"
copy_owned_legacy "$E2E3_HOME/.gemini/config/skills/$SKILL_NAME"
copy_owned_legacy "$E2E3_HOME/.gemini/antigravity-cli/skills/$SKILL_NAME"
copy_owned_legacy "$E2E3_HOME/.fx/skills/$SKILL_NAME"
before_snap="$(snapshot_tree "$E2E3_HOME")"
set +e
(
  cd "$E2E3_PROJ"
  HOME="$E2E3_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --global
) | tee "$TMPDIR/e2e3-doctor1.log"
doc_rc=${PIPESTATUS[0]}
set -e
[[ "$doc_rc" -eq 1 ]] || fail "doctor on legacy layout should exit 1, got $doc_rc"
after_snap="$(snapshot_tree "$E2E3_HOME")"
[[ "$before_snap" == "$after_snap" ]] || fail "doctor dry-run changed the disk"
for p in \
  "$E2E3_HOME/.claude/skills/$SKILL_NAME" \
  "$E2E3_HOME/.grok/skills/$SKILL_NAME" \
  "$E2E3_HOME/.gemini/config/skills/$SKILL_NAME" \
  "$E2E3_HOME/.gemini/antigravity-cli/skills/$SKILL_NAME" \
  "$E2E3_HOME/.fx/skills/$SKILL_NAME"
do
  grep -F -q "$p" "$TMPDIR/e2e3-doctor1.log" || fail "doctor did not list legacy path $p"
done

set +e
(
  cd "$E2E3_PROJ"
  HOME="$E2E3_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --global --fix
) | tee "$TMPDIR/e2e3-fix.log"
fix_rc=${PIPESTATUS[0]}
set -e
[[ "$fix_rc" -eq 0 ]] || fail "doctor --fix should exit 0, got $fix_rc"
[[ -d "$E2E3_HOME/.agents/.skill-trash" ]] || fail "doctor --fix did not create trash"
assert_clean_layout "$E2E3_HOME" global

set +e
(
  cd "$E2E3_PROJ"
  HOME="$E2E3_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --global
) | tee "$TMPDIR/e2e3-doctor2.log"
doc2_rc=${PIPESTATUS[0]}
set -e
[[ "$doc2_rc" -eq 0 ]] || fail "doctor after fix should exit 0, got $doc2_rc"

trash_before="$(find "$E2E3_HOME/.agents/.skill-trash" | sort)"
set +e
(
  cd "$E2E3_PROJ"
  HOME="$E2E3_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --global --fix
) | tee "$TMPDIR/e2e3-fix2.log"
fix2_rc=${PIPESTATUS[0]}
set -e
[[ "$fix2_rc" -eq 0 ]] || fail "second doctor --fix should exit 0, got $fix2_rc"
trash_after="$(find "$E2E3_HOME/.agents/.skill-trash" | sort)"
[[ "$trash_before" == "$trash_after" ]] || fail "second doctor --fix moved something"
echo "✓ E2E 3 passed"

echo ""
echo "======== E2E 4: broken Claude adapter ========"
E2E4_HOME="$TMPDIR/e2e4-home"
E2E4_PROJ="$TMPDIR/e2e4-proj"
make_fake_harness_home "$E2E4_HOME"
mkdir -p "$E2E4_HOME/.claude/skills" "$E2E4_PROJ"
ln -s "../../.agents/skills/$SKILL_NAME" "$E2E4_HOME/.claude/skills/$SKILL_NAME"
set +e
(
  cd "$E2E4_PROJ"
  HOME="$E2E4_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --global
) | tee "$TMPDIR/e2e4-doctor.log"
e4_rc=${PIPESTATUS[0]}
set -e
[[ "$e4_rc" -eq 1 ]] || fail "doctor should exit 1 for broken link"
grep -q "broken-link" "$TMPDIR/e2e4-doctor.log" || fail "doctor did not list broken-link"
(
  cd "$E2E4_PROJ"
  HOME="$E2E4_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --global --fix
) | tee "$TMPDIR/e2e4-fix.log" || true
assert_absent "$E2E4_HOME/.claude/skills/$SKILL_NAME"
find "$E2E4_HOME/.agents/.skill-trash" -name "$SKILL_NAME" | grep -q . || fail "broken link was not moved to trash"
echo "✓ E2E 4 passed"

echo ""
echo "======== E2E 5: install twice identical tree ========"
E2E5_HOME="$TMPDIR/e2e5-home"
E2E5_PROJ="$TMPDIR/e2e5-proj"
make_fake_harness_home "$E2E5_HOME"
mkdir -p "$E2E5_PROJ"
(
  cd "$E2E5_PROJ"
  HOME="$E2E5_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --global
)
snap1="$(snapshot_tree "$E2E5_HOME")"
(
  cd "$E2E5_PROJ"
  HOME="$E2E5_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --global
)
snap2="$(snapshot_tree "$E2E5_HOME")"
[[ "$snap1" == "$snap2" ]] || fail "second install changed the tree"
echo "✓ E2E 5 passed"

echo ""
echo "======== E2E 6: project scope (repeat 1 and 3) ========"
E2E6_HOME="$TMPDIR/e2e6-home"
E2E6_PROJ="$TMPDIR/e2e6-proj"
mkdir -p "$E2E6_HOME" "$E2E6_PROJ/.claude" "$E2E6_PROJ/.git"
(
  cd "$E2E6_PROJ"
  HOME="$E2E6_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --project
) | tee "$TMPDIR/e2e6-install.log"
assert_clean_layout "$E2E6_PROJ" project
assert_absent "$E2E6_HOME/.agents/skills/$SKILL_NAME"

# project doctor before/after with legacy project layout
E2E6B_HOME="$TMPDIR/e2e6b-home"
E2E6B_PROJ="$TMPDIR/e2e6b-proj"
mkdir -p "$E2E6B_HOME" "$E2E6B_PROJ/.claude" "$E2E6B_PROJ/.git"
copy_owned_legacy "$E2E6B_PROJ/.grok/skills/$SKILL_NAME"
copy_owned_legacy "$E2E6B_PROJ/.claude/skills/$SKILL_NAME"
before_p="$(snapshot_tree "$E2E6B_PROJ")"
set +e
(
  cd "$E2E6B_PROJ"
  HOME="$E2E6B_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --project
) | tee "$TMPDIR/e2e6-doctor1.log"
p_rc=${PIPESTATUS[0]}
set -e
[[ "$p_rc" -eq 1 ]] || fail "project doctor should exit 1 on legacy layout"
after_p="$(snapshot_tree "$E2E6B_PROJ")"
[[ "$before_p" == "$after_p" ]] || fail "project doctor dry-run changed disk"
grep -F -q "$E2E6B_PROJ/.grok/skills/$SKILL_NAME" "$TMPDIR/e2e6-doctor1.log" || fail "project doctor missed .grok legacy path"

set +e
(
  cd "$E2E6B_PROJ"
  HOME="$E2E6B_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --project --fix
) | tee "$TMPDIR/e2e6-fix.log"
pf_rc=${PIPESTATUS[0]}
set -e
[[ "$pf_rc" -eq 0 ]] || fail "project doctor --fix should exit 0, got $pf_rc"
assert_clean_layout "$E2E6B_PROJ" project
[[ -d "$E2E6B_PROJ/.agents/.skill-trash" ]] || fail "project trash missing"

set +e
(
  cd "$E2E6B_PROJ"
  HOME="$E2E6B_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" doctor --project
) | tee "$TMPDIR/e2e6-doctor2.log"
p2_rc=${PIPESTATUS[0]}
set -e
[[ "$p2_rc" -eq 0 ]] || fail "project doctor after fix should exit 0"
echo "✓ E2E 6 passed"

echo ""
echo "======== E2E 7: fx doctor skills (if fx installed) ========"
if command -v fx >/dev/null 2>&1 && fx --version 2>/dev/null | grep -qE '^[0-9]'; then
  E2E7_HOME="$TMPDIR/e2e7-home"
  E2E7_PROJ="$TMPDIR/e2e7-proj"
  make_fake_harness_home "$E2E7_HOME"
  mkdir -p "$E2E7_PROJ"
  (
    cd "$E2E7_PROJ"
    HOME="$E2E7_HOME" GROK_BUILD_SKILL_ROOT="$REPO_ROOT" bash "$INSTALL_SH" --global
  )
  fx_doc="$(
    cd "$E2E7_PROJ"
    HOME="$E2E7_HOME" fx doctor skills 2>&1 || true
  )"
  echo "$fx_doc" | tee "$TMPDIR/e2e7-fx.log"
  assert_real_dir "$E2E7_HOME/.agents/skills/$SKILL_NAME"
  assert_absent "$E2E7_HOME/.fx/skills/$SKILL_NAME"
  # fx 0.0.21 doctor skills reports load health, not skill names.
  echo "$fx_doc" | grep -qi "skill" || fail "fx doctor skills produced no skills report"
  name_hits="$(echo "$fx_doc" | grep -c "$SKILL_NAME" || true)"
  if [[ "$name_hits" -gt 1 ]]; then
    fail "fx doctor skills listed $SKILL_NAME more than once"
  fi
  echo "✓ E2E 7: fx doctor skills completed; canonical copy is unique on disk"
else
  echo "fx is not installed on this runner; E2E 7 skipped"
fi

echo ""
echo "✅ All smoke tests passed"
