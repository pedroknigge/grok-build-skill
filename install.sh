#!/usr/bin/env bash
# grok-build skill installer — v3.3 (idempotent, skill install contract v1)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/pedroknigge/grok-build-skill/main/install.sh | bash
# Or, from a local clone (recommended for development):
#   ./install.sh
#
# Local tree override (optional):
#   GROK_BUILD_SKILL_ROOT=/path/to/clone ./install.sh
#   GROK_BUILD_SKILL_RAW=https://raw.githubusercontent.com/.../main ./install.sh  # remote base
#
# Writes one real copy to ~/.agents/skills/grok-build (or <project>/.agents/skills/grok-build
# with --project). Claude Code gets a symlink adapter. Legacy per-host copies are moved
# to .agents/.skill-trash. Codex keeps one AGENTS.md block.
#
# Flags:
#   --global          Install under $HOME (default)
#   --project         Install under the current directory
#   --root PATH       Project install under PATH
#   --uninstall       Remove canonical, Claude adapter, and owned legacy copies
#   --fx              No-op: fx reads ~/.agents/skills (and project .agents/skills)
#   doctor            Dry-run duplicate/legacy report (exit 0 clean, 1 findings, 2 usage)
#   doctor --fix      Move owned leftovers to trash
#   doctor --json     Machine-readable doctor output

set -euo pipefail

REPO_RAW="${GROK_BUILD_SKILL_RAW:-https://raw.githubusercontent.com/pedroknigge/grok-build-skill/main}"
SKILL_REL="skills/grok-build"
SKILL_MD="${SKILL_REL}/SKILL.md"
SKILL_NAME="grok-build"
BEGIN_MARKER="<!-- BEGIN grok-build skill -->"
END_MARKER="<!-- END grok-build skill -->"

REFERENCE_FILES=(
  "flags-1.0.md"
  "output-formats.md"
  "sessions-and-resume.md"
  "failure-modes.md"
  "quality-without-best-of-n.md"
  "prompt-templates.md"
)

cyan()  { printf "\033[36m%s\033[0m\n" "$1"; }
green() { printf "\033[32m%s\033[0m\n" "$1"; }
yellow(){ printf "\033[33m%s\033[0m\n" "$1"; }
red()   { printf "\033[31m%s\033[0m\n" "$1"; }

UNINSTALL=0
FORCE_FX=0
DOCTOR=0
DOCTOR_FIX=0
DOCTOR_JSON=0
SCOPE="global"
SCOPE_SET=0
ROOT_PATH=""

usage() {
  cat <<'EOF'
Usage: install.sh [--global|--project|--root PATH] [--uninstall] [--fx]
       install.sh doctor [--global|--project|--root PATH] [--json] [--fix]
EOF
}

if [[ "${1:-}" == "doctor" ]]; then
  DOCTOR=1
  shift
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --uninstall)
      UNINSTALL=1
      ;;
    --fx)
      FORCE_FX=1
      ;;
    --global)
      SCOPE="global"
      SCOPE_SET=1
      ;;
    --project)
      SCOPE="project"
      SCOPE_SET=1
      ;;
    --root)
      SCOPE="project"
      SCOPE_SET=1
      ROOT_PATH="${2:-}"
      if [[ -z "$ROOT_PATH" ]]; then
        red "ERROR: --root needs a path" >&2
        if [[ "$DOCTOR" -eq 1 ]]; then exit 2; else exit 1; fi
      fi
      shift
      ;;
    --fix)
      if [[ "$DOCTOR" -ne 1 ]]; then
        red "ERROR: --fix is only valid with doctor" >&2
        exit 1
      fi
      DOCTOR_FIX=1
      ;;
    --json)
      if [[ "$DOCTOR" -ne 1 ]]; then
        red "ERROR: --json is only valid with doctor" >&2
        exit 1
      fi
      DOCTOR_JSON=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      red "ERROR: unknown argument: $1" >&2
      usage >&2
      if [[ "$DOCTOR" -eq 1 ]]; then exit 2; else exit 1; fi
      ;;
  esac
  shift
done

if [[ "$DOCTOR" -eq 1 && "$UNINSTALL" -eq 1 ]]; then
  red "ERROR: doctor cannot be combined with --uninstall" >&2
  exit 2
fi

resolve_skill_root() {
  if [[ -n "${GROK_BUILD_SKILL_ROOT:-}" ]]; then
    local root
    root="$(cd -P "$GROK_BUILD_SKILL_ROOT" 2>/dev/null && pwd || true)"
    if [[ -n "$root" && -f "$root/$SKILL_MD" ]]; then
      echo "$root"
      return 0
    fi
    red "ERROR: GROK_BUILD_SKILL_ROOT=$GROK_BUILD_SKILL_ROOT does not contain $SKILL_MD" >&2
    exit 1
  fi

  local src="${BASH_SOURCE[0]:-}"
  if [[ -z "$src" || "$src" == "bash" || "$src" == "-bash" || "$src" == "sh" || "$src" == "-"* ]]; then
    return 1
  fi
  if [[ ! -f "$src" ]]; then
    return 1
  fi

  local dir
  dir="$(cd -P "$(dirname "$src")" 2>/dev/null && pwd || true)"
  if [[ -n "$dir" && -f "$dir/$SKILL_MD" ]]; then
    echo "$dir"
    return 0
  fi
  return 1
}

SKILL_ROOT=""
if SKILL_ROOT="$(resolve_skill_root)"; then
  :
else
  SKILL_ROOT=""
fi

SKILL_PLACE_TMP=""
cleanup_skill_place_tmp() {
  if [[ -n "${SKILL_PLACE_TMP}" && -f "${SKILL_PLACE_TMP}" ]]; then
    rm -f "$SKILL_PLACE_TMP"
  fi
}
trap cleanup_skill_place_tmp EXIT

load_skill_place() {
  local candidate=""
  if [[ -n "$SKILL_ROOT" && -f "$SKILL_ROOT/skill-place.sh" ]]; then
    candidate="$SKILL_ROOT/skill-place.sh"
  else
    local src="${BASH_SOURCE[0]:-}"
    if [[ -n "$src" && -f "$src" ]]; then
      local dir
      dir="$(cd -P "$(dirname "$src")" 2>/dev/null && pwd || true)"
      if [[ -n "$dir" && -f "$dir/skill-place.sh" ]]; then
        candidate="$dir/skill-place.sh"
      fi
    fi
  fi
  if [[ -z "$candidate" ]]; then
    SKILL_PLACE_TMP="$(mktemp)"
    curl -fsSL "$REPO_RAW/skill-place.sh" -o "$SKILL_PLACE_TMP"
    candidate="$SKILL_PLACE_TMP"
  fi
  # shellcheck disable=SC1090
  source "$candidate"
}

require_references() {
  local dest_dir="$1"
  local ref missing=0
  for ref in "${REFERENCE_FILES[@]}"; do
    if [[ ! -s "$dest_dir/references/$ref" ]]; then
      red "ERROR: missing or empty reference after install: $dest_dir/references/$ref" >&2
      missing=1
    fi
  done
  if [[ "$missing" -ne 0 ]]; then
    red "ERROR: full references/ set is required (SKILL.md + all shipped references)." >&2
    exit 1
  fi
  if [[ ! -s "$dest_dir/SKILL.md" ]]; then
    red "ERROR: missing or empty $dest_dir/SKILL.md" >&2
    exit 1
  fi
}

stage_skill_tree() {
  local dest_dir="$1"
  mkdir -p "$dest_dir/references"
  if [[ -n "$SKILL_ROOT" && -f "$SKILL_ROOT/$SKILL_MD" ]]; then
    cp "$SKILL_ROOT/$SKILL_MD" "$dest_dir/SKILL.md"
    local ref
    for ref in "${REFERENCE_FILES[@]}"; do
      if [[ ! -f "$SKILL_ROOT/$SKILL_REL/references/$ref" ]]; then
        red "ERROR: local tree missing $SKILL_ROOT/$SKILL_REL/references/$ref" >&2
        exit 1
      fi
      cp "$SKILL_ROOT/$SKILL_REL/references/$ref" "$dest_dir/references/$ref"
    done
  else
    curl -fsSL "$REPO_RAW/$SKILL_MD" -o "$dest_dir/SKILL.md"
    local ref
    for ref in "${REFERENCE_FILES[@]}"; do
      curl -fsSL "$REPO_RAW/$SKILL_REL/references/$ref" -o "$dest_dir/references/$ref"
    done
  fi
  require_references "$dest_dir"
}

fetch_skill_stdout() {
  if [[ -n "$SKILL_ROOT" && -f "$SKILL_ROOT/$SKILL_MD" ]]; then
    cat "$SKILL_ROOT/$SKILL_MD"
    echo ""
    echo "<!-- references: install full skills/grok-build/ (including references/) for offline detail tables -->"
    echo "<!-- Available next to SKILL.md after directory install: references/*.md -->"
  else
    curl -fsSL "$REPO_RAW/$SKILL_MD"
    echo ""
    echo "<!-- references: see repo skills/grok-build/references/ for flags, sessions, formats, quality patterns -->"
  fi
}

strip_block() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp)"
  awk -v b="$BEGIN_MARKER" -v e="$END_MARKER" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip   { print }
  ' "$file" > "$tmp"
  awk 'NF {p=1} p {print}' "$tmp" | awk '
    { lines[NR] = $0 }
    END {
      n = NR
      while (n > 0 && lines[n] ~ /^[[:space:]]*$/) { n-- }
      for (i = 1; i <= n; i++) print lines[i]
    }
  ' > "$file"
  rm -f "$tmp"
}

scope_args() {
  if [[ "$SCOPE" == "project" ]]; then
    if [[ -n "$ROOT_PATH" ]]; then
      printf '%s\n' --root "$ROOT_PATH"
    else
      printf '%s\n' --project
    fi
  else
    printf '%s\n' --global
  fi
}

project_base() {
  if [[ -n "$ROOT_PATH" ]]; then
    printf '%s\n' "$ROOT_PATH"
  else
    pwd
  fi
}

canonical_path() {
  if [[ "$SCOPE" == "project" ]]; then
    printf '%s\n' "$(project_base)/.agents/skills/$SKILL_NAME"
  else
    printf '%s\n' "$HOME/.agents/skills/$SKILL_NAME"
  fi
}

codex_wanted() {
  command -v codex >/dev/null 2>&1 || [[ -d "$HOME/.codex" ]]
}

update_codex() {
  local uninstall="$1"
  local target="$HOME/.codex/AGENTS.md"
  mkdir -p "$(dirname "$target")"
  touch "$target"

  local had_codex_block=0
  if grep -F -qx "$BEGIN_MARKER" "$target" 2>/dev/null; then
    had_codex_block=1
  fi
  strip_block "$target"

  if [[ "$uninstall" -eq 1 ]]; then
    if [[ "$had_codex_block" -eq 1 ]]; then
      green "✓ Removed from Codex AGENTS.md → $target"
      return 0
    fi
    return 1
  fi

  {
    [[ -s "$target" ]] && echo ""
    echo "$BEGIN_MARKER"
    fetch_skill_stdout
    echo ""
    echo "$END_MARKER"
  } >> "$target"
  green "✓ Updated Codex AGENTS.md   → $target"
  return 0
}

load_skill_place

if [[ "$FORCE_FX" -eq 1 ]]; then
  yellow "fx reads ~/.agents/skills (project: .agents/skills). --fx is a no-op; nothing is written under .fx/skills."
fi

if [[ "$DOCTOR" -eq 1 ]]; then
  args=(doctor --name "$SKILL_NAME")
  while IFS= read -r a; do args+=("$a"); done < <(scope_args)
  [[ "$DOCTOR_JSON" -eq 1 ]] && args+=(--json)
  [[ "$DOCTOR_FIX" -eq 1 ]] && args+=(--fix)
  set +e
  skill_place_main "${args[@]}"
  rc=$?
  set -e
  exit "$rc"
fi

installed_any=0
removed_any=0

if [[ "$UNINSTALL" -eq 1 ]]; then
  cyan "→ grok-build skill uninstaller"
else
  cyan "→ grok-build skill installer (v3.3 / Grok Build CLI 1.0.48 — contract v1, idempotent)"
  if [[ -n "$SKILL_ROOT" ]]; then
    cyan "  source: local tree $SKILL_ROOT"
  else
    cyan "  source: remote $REPO_RAW"
  fi
fi

place_args=(--name "$SKILL_NAME")
while IFS= read -r a; do place_args+=("$a"); done < <(scope_args)

if [[ "$UNINSTALL" -eq 1 ]]; then
  uninstall_log="$(mktemp)"
  skill_place_main uninstall "${place_args[@]}" | tee "$uninstall_log"
  if grep -q '^removed ' "$uninstall_log"; then
    removed_any=1
    green "✓ Removed owned skill paths for scope $SCOPE"
  fi
  rm -f "$uninstall_log"
  if [[ "$SCOPE" == "global" ]] && codex_wanted; then
    if update_codex 1; then
      removed_any=1
    fi
  fi
  # Also clean a project copy in CWD when uninstalling globally from a project tree.
  if [[ "$SCOPE" == "global" && "$SCOPE_SET" -eq 0 ]]; then
    if [[ -e ".agents/skills/$SKILL_NAME" || -L ".agents/skills/$SKILL_NAME" \
       || -e ".grok/skills/$SKILL_NAME" || -L ".grok/skills/$SKILL_NAME" \
       || -e ".claude/skills/$SKILL_NAME" || -L ".claude/skills/$SKILL_NAME" ]]; then
      skill_place_main uninstall --name "$SKILL_NAME" --project
      green "✓ Removed project copy under $(pwd)"
      removed_any=1
    fi
  fi
else
  STAGE="$(mktemp -d)"
  stage_skill_tree "$STAGE"
  skill_place_main install "${place_args[@]}" --src "$STAGE"
  rm -rf "$STAGE"
  green "✓ Installed canonical copy → $(canonical_path)/SKILL.md (+ references/)"
  installed_any=1
  if [[ "$SCOPE" == "global" ]] && codex_wanted; then
    update_codex 0
  fi
  # Upgrade sweep: move owned project leftovers in CWD without creating a project copy.
  if [[ "$SCOPE" == "global" ]]; then
    skill_place_main sweep_legacy --name "$SKILL_NAME" --project
  fi
fi

if [[ "$UNINSTALL" -eq 1 ]]; then
  if [[ "$removed_any" -eq 0 ]]; then
    yellow "Nothing to remove — no install found."
    exit 0
  fi
  cyan "→ Done. The grok-build skill has been removed."
  exit 0
fi

if [[ "$installed_any" -eq 0 ]]; then
  yellow "Install did not write a canonical copy."
  exit 1
fi

cyan "→ Done. Hosts that read .agents/skills load /grok-build or \$grok-build from the canonical copy."
cyan "  Claude Code uses the adapter under .claude/skills/grok-build when Claude is present."
cyan "  Skill 3.3 targets Grok Build CLI 1.0.48 (dead flags removed; default model grok-4.7)."
cyan "  doctor: ./install.sh doctor    clean leftovers: ./install.sh doctor --fix"
cyan "  Project scope: ./install.sh --project"
cyan "  To remove: ./install.sh --uninstall"
