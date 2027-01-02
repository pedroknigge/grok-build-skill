#!/usr/bin/env bash
# skill-place.sh — vendored skill placement module
# contract: skill-install-contract-v1
# body-sha256: 814f4b1a80f9dcf47981304714b37e4dd71b288e0a996e3f0355e19154cfc224
# SKILL_PLACE_BODY_BEGIN
# Four verbs: install, cleanup_legacy, doctor, uninstall.
# Hides roots, ownership, trash, junctions, and the double-load table.
#
# Usage (sourced or executed):
#   skill-place.sh install --name NAME --src DIR [--global|--project|--root PATH]
#   skill-place.sh cleanup_legacy --name NAME [--global|--project|--root PATH]
#   skill-place.sh doctor --name NAME [--global|--project|--root PATH] [--json] [--fix]
#   skill-place.sh uninstall --name NAME [--global|--project|--root PATH]
#
# doctor: dry run unless --fix. Exit 0 clean, 1 findings, 2 usage error.
# --fix MOVES owned leftovers into .agents/.skill-trash (never deletes).

# When executed, enable strict mode. When sourced, leave the caller's flags alone
# except we still need nounset-safe defaults inside functions.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
fi

SKILL_PLACE_CONTRACT="skill-install-contract-v1"

skill_place_usage() {
  cat <<'EOF'
Usage:
  skill-place.sh install --name NAME --src DIR [--global|--project|--root PATH]
  skill-place.sh cleanup_legacy --name NAME [--global|--project|--root PATH]
  skill-place.sh doctor --name NAME [--global|--project|--root PATH] [--json] [--fix]
  skill-place.sh uninstall --name NAME [--global|--project|--root PATH]
EOF
}

skill_place_is_windows() {
  case "$(uname -s 2>/dev/null || true)" in
    MINGW*|MSYS*|CYGWIN*|Windows_NT) return 0 ;;
  esac
  [[ "${OS:-}" == "Windows_NT" ]]
}

skill_place_abspath() {
  local p="$1"
  if [[ -d "$p" ]]; then
    (cd -P "$p" 2>/dev/null && pwd) && return 0
  fi
  local dir base
  dir="$(dirname "$p")"
  base="$(basename "$p")"
  if [[ -d "$dir" ]]; then
    dir="$(cd -P "$dir" 2>/dev/null && pwd)" || dir="$(dirname "$p")"
    printf '%s/%s\n' "$dir" "$base"
    return 0
  fi
  printf '%s\n' "$p"
}

skill_place_realpath() {
  local p="$1"
  if command -v realpath >/dev/null 2>&1; then
    realpath "$p" 2>/dev/null && return 0
  fi
  if [[ -L "$p" || -e "$p" ]]; then
    if [[ -d "$p" ]]; then
      (cd -P "$p" 2>/dev/null && pwd) && return 0
    fi
    local dir base
    dir="$(dirname "$p")"
    base="$(basename "$p")"
    dir="$(cd -P "$dir" 2>/dev/null && pwd)" || return 1
    if [[ -L "$dir/$base" ]]; then
      local tgt
      tgt="$(readlink "$dir/$base")"
      case "$tgt" in
        /*) skill_place_realpath "$tgt" ;;
        *) skill_place_realpath "$dir/$tgt" ;;
      esac
      return $?
    fi
    printf '%s/%s\n' "$dir" "$base"
    return 0
  fi
  return 1
}

skill_place_relpath() {
  local target="$1" base="$2"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import os,sys; print(os.path.relpath(sys.argv[1], sys.argv[2]))' "$target" "$base"
    return 0
  fi
  # Fallback for the contract's standard layout.
  printf '%s\n' "../../.agents/skills/$(basename "$target")"
}

skill_place_mtime() {
  local p="$1"
  if stat -c %Y "$p" >/dev/null 2>&1; then
    stat -c %Y "$p"
  elif stat -f %m "$p" >/dev/null 2>&1; then
    stat -f %m "$p"
  else
    echo 0
  fi
}

skill_place_frontmatter_name() {
  local skill_md="$1"
  [[ -f "$skill_md" ]] || return 1
  awk '
    BEGIN { fm=0 }
    NR==1 && $0 ~ /^---[[:space:]]*$/ { fm=1; next }
    fm==1 && $0 ~ /^---[[:space:]]*$/ { exit }
    fm==1 && $0 ~ /^name:[[:space:]]*/ {
      sub(/^name:[[:space:]]*/, "", $0)
      gsub(/^["'\'']|["'\'']$/, "", $0)
      print
      exit
    }
  ' "$skill_md"
}

skill_place_is_junction() {
  local p="$1"
  skill_place_is_windows || return 1
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$p" <<'PY'
import os, sys
p = sys.argv[1]
is_j = getattr(os.path, "isjunction", None)
if callable(getattr(__import__("pathlib").Path, "is_junction", None)):
    from pathlib import Path
    sys.exit(0 if Path(p).is_junction() else 1)
try:
    st = os.lstat(p)
except OSError:
    sys.exit(1)
tag = getattr(st, "st_reparse_tag", 0)
sys.exit(0 if tag == 0xA0000003 else 1)
PY
    return $?
  fi
  return 1
}

skill_place_is_link() {
  local p="$1"
  [[ -L "$p" ]] && return 0
  skill_place_is_junction "$p"
}

skill_place_link_target() {
  local p="$1"
  if [[ -L "$p" ]]; then
    readlink "$p"
    return 0
  fi
  if skill_place_is_junction "$p" && command -v python3 >/dev/null 2>&1; then
    python3 -c 'import os,sys; print(os.readlink(sys.argv[1]))' "$p" 2>/dev/null && return 0
  fi
  return 1
}

skill_place_resolve_link() {
  local p="$1" tgt dir
  tgt="$(skill_place_link_target "$p")" || return 1
  case "$tgt" in
    /*) printf '%s\n' "$tgt" ;;
    *)
      dir="$(cd -P "$(dirname "$p")" 2>/dev/null && pwd || dirname "$p")"
      printf '%s\n' "$dir/$tgt"
      ;;
  esac
}

skill_place_remove_link_only() {
  local p="$1"
  if [[ -L "$p" ]]; then
    rm -f "$p"
    return 0
  fi
  if skill_place_is_junction "$p"; then
    rmdir "$p" 2>/dev/null || rm -f "$p"
    return 0
  fi
  return 1
}

skill_place_home() {
  printf '%s\n' "${HOME:?HOME is required}"
}

skill_place_claude_home() {
  if [[ -n "${CLAUDE_CONFIG_DIR:-}" ]]; then
    printf '%s\n' "$CLAUDE_CONFIG_DIR"
  else
    printf '%s\n' "$(skill_place_home)/.claude"
  fi
}

skill_place_codex_home() {
  if [[ -n "${CODEX_HOME:-}" ]]; then
    printf '%s\n' "$CODEX_HOME"
  else
    printf '%s\n' "$(skill_place_home)/.codex"
  fi
}

skill_place_grok_home() {
  if [[ -n "${GROK_HOME:-}" ]]; then
    printf '%s\n' "$GROK_HOME"
  else
    printf '%s\n' "$(skill_place_home)/.grok"
  fi
}

skill_place_fx_home() {
  if [[ -n "${FX_HOME:-}" ]]; then
    printf '%s\n' "$FX_HOME"
  else
    printf '%s\n' "$(skill_place_home)/.fx"
  fi
}

skill_place_opencode_config() {
  if [[ -n "${OPENCODE_CONFIG_DIR:-}" ]]; then
    printf '%s\n' "$OPENCODE_CONFIG_DIR"
  else
    printf '%s\n' "$(skill_place_home)/.config/opencode"
  fi
}

skill_place_qwen_home() {
  if [[ -n "${QWEN_HOME:-}" ]]; then
    printf '%s\n' "$QWEN_HOME"
  else
    printf '%s\n' "$(skill_place_home)/.qwen"
  fi
}

# Print "id|absolute-root" lines for the active scope.
skill_place_roots() {
  local scope="$1" base="$2"
  local home
  home="$(skill_place_home)"
  if [[ "$scope" == "global" ]]; then
    printf '%s\n' \
      "agents|$home/.agents/skills" \
      "claude|$(skill_place_claude_home)/skills" \
      "codex|$(skill_place_codex_home)/skills" \
      "grok|$(skill_place_grok_home)/skills" \
      "cursor|$home/.cursor/skills" \
      "fx|$(skill_place_fx_home)/skills" \
      "opencode|$home/.opencode/skills" \
      "opencode-config|$(skill_place_opencode_config)/skills" \
      "qwen|$(skill_place_qwen_home)/skills" \
      "orca|$home/.orca/skills" \
      "gemini|$home/.gemini/skills" \
      "gemini-config|$home/.gemini/config/skills" \
      "gemini-agy-cli|$home/.gemini/antigravity-cli/skills" \
      "gemini-agy|$home/.gemini/antigravity/skills" \
      "copilot|$home/.copilot/skills" \
      "devin|$home/.config/devin/skills" \
      "windsurf|$home/.codeium/windsurf/skills"
  else
    printf '%s\n' \
      "agents|$base/.agents/skills" \
      "claude|$base/.claude/skills" \
      "codex|$base/.codex/skills" \
      "grok|$base/.grok/skills" \
      "cursor|$base/.cursor/skills" \
      "fx|$base/.fx/skills" \
      "opencode|$base/.opencode/skills" \
      "qwen|$base/.qwen/skills" \
      "gemini|$base/.gemini/skills" \
      "github|$base/.github/skills" \
      "windsurf|$base/.windsurf/skills" \
      "devin|$base/.devin/skills" \
      "agent|$base/.agent/skills"
  fi
}

skill_place_canonical_dir() {
  local scope="$1" base="$2" name="$3"
  if [[ "$scope" == "global" ]]; then
    printf '%s\n' "$(skill_place_home)/.agents/skills/$name"
  else
    printf '%s\n' "$base/.agents/skills/$name"
  fi
}

skill_place_claude_skills_dir() {
  local scope="$1" base="$2"
  if [[ "$scope" == "global" ]]; then
    printf '%s\n' "$(skill_place_claude_home)/skills"
  else
    printf '%s\n' "$base/.claude/skills"
  fi
}

skill_place_agents_skills_dir() {
  local scope="$1" base="$2"
  if [[ "$scope" == "global" ]]; then
    printf '%s\n' "$(skill_place_home)/.agents/skills"
  else
    printf '%s\n' "$base/.agents/skills"
  fi
}

skill_place_trash_root() {
  local scope="$1" base="$2"
  if [[ "$scope" == "global" ]]; then
    printf '%s\n' "$(skill_place_home)/.agents/.skill-trash"
  else
    printf '%s\n' "$base/.agents/.skill-trash"
  fi
}

skill_place_claude_dir_is_agents() {
  local scope="$1" base="$2"
  local claude_skills agents_skills c a
  claude_skills="$(skill_place_claude_skills_dir "$scope" "$base")"
  agents_skills="$(skill_place_agents_skills_dir "$scope" "$base")"
  [[ -e "$claude_skills" || -L "$claude_skills" ]] || return 1
  c="$(skill_place_realpath "$claude_skills" 2>/dev/null || true)"
  a="$(skill_place_realpath "$agents_skills" 2>/dev/null || true)"
  [[ -n "$c" && -n "$a" && "$c" == "$a" ]]
}

skill_place_claude_present() {
  local scope="$1" base="$2"
  if [[ "$scope" == "global" ]]; then
    command -v claude >/dev/null 2>&1 && return 0
    [[ -d "$(skill_place_claude_home)" ]] && return 0
    return 1
  fi
  [[ -d "$base/.claude" ]] && return 0
  return 1
}

skill_place_adapter_exists() {
  local scope="$1" base="$2" name="$3"
  local adapter
  adapter="$(skill_place_claude_skills_dir "$scope" "$base")/$name"
  [[ -e "$adapter" || -L "$adapter" ]]
}

skill_place_canonical_ok() {
  local canon="$1" name="$2"
  [[ -d "$canon" && ! -L "$canon" ]] || return 1
  local fm
  fm="$(skill_place_frontmatter_name "$canon/SKILL.md" 2>/dev/null || true)"
  [[ "$fm" == "$name" ]]
}

# Ownership: real folder whose SKILL.md name equals skill name;
# link whose target resolves to canonical; broken link whose target ends in .agents/skills/<name>
skill_place_owned() {
  local path="$1" name="$2" canon="$3"
  if skill_place_is_link "$path"; then
    local resolved target
    target="$(skill_place_link_target "$path" 2>/dev/null || true)"
    resolved="$(skill_place_resolve_link "$path" 2>/dev/null || true)"
    if [[ -n "$resolved" ]]; then
      local rp cr
      rp="$(skill_place_realpath "$resolved" 2>/dev/null || true)"
      cr="$(skill_place_realpath "$canon" 2>/dev/null || true)"
      if [[ -n "$rp" && -n "$cr" && "$rp" == "$cr" ]]; then
        return 0
      fi
      if [[ -e "$resolved" ]]; then
        return 1
      fi
    fi
    case "$target" in
      *".agents/skills/$name"|*".agents/skills/$name/") return 0 ;;
    esac
    return 1
  fi
  if [[ -d "$path" ]]; then
    local fm
    fm="$(skill_place_frontmatter_name "$path/SKILL.md" 2>/dev/null || true)"
    [[ "$fm" == "$name" ]]
    return $?
  fi
  return 1
}

skill_place_is_foreign() {
  local path="$1" name="$2" canon="$3"
  [[ -e "$path" || -L "$path" ]] || return 1
  skill_place_owned "$path" "$name" "$canon" && return 1
  return 0
}

skill_place_adapter_ok() {
  local adapter="$1" canon="$2"
  skill_place_is_link "$adapter" || return 1
  local resolved rp cr
  resolved="$(skill_place_resolve_link "$adapter" 2>/dev/null || true)"
  [[ -n "$resolved" ]] || return 1
  rp="$(skill_place_realpath "$resolved" 2>/dev/null || true)"
  cr="$(skill_place_realpath "$canon" 2>/dev/null || true)"
  [[ -n "$rp" && -n "$cr" && "$rp" == "$cr" && -d "$canon" ]]
}

skill_place_copy_tree() {
  local src="$1" dest="$2"
  mkdir -p "$dest"
  # Copy contents, including references/. Do not follow dest if it is a link.
  if skill_place_is_link "$dest"; then
    skill_place_remove_link_only "$dest"
    mkdir -p "$dest"
  fi
  cp -R "$src"/. "$dest"/
}

skill_place_ensure_adapter() {
  local scope="$1" base="$2" name="$3"
  local canon adapter claude_skills
  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"
  claude_skills="$(skill_place_claude_skills_dir "$scope" "$base")"
  adapter="$claude_skills/$name"

  if skill_place_claude_dir_is_agents "$scope" "$base"; then
    return 0
  fi
  if ! skill_place_canonical_ok "$canon" "$name"; then
    return 0
  fi

  local want=0
  if skill_place_claude_present "$scope" "$base"; then
    want=1
  elif skill_place_adapter_exists "$scope" "$base" "$name"; then
    want=1
  fi
  [[ "$want" -eq 1 ]] || return 0

  mkdir -p "$claude_skills"

  if skill_place_adapter_ok "$adapter" "$canon"; then
    return 0
  fi

  if [[ -e "$adapter" || -L "$adapter" ]]; then
    if skill_place_owned "$adapter" "$name" "$canon"; then
      skill_place_move_to_trash "$scope" "$base" "$name" "claude" "$adapter"
    else
      # Foreign occupant: leave it.
      return 0
    fi
  fi

  local rel
  rel="$(skill_place_relpath "$canon" "$claude_skills")"

  if skill_place_is_windows; then
    local abs_canon
    abs_canon="$(skill_place_abspath "$canon")"
    if cmd.exe /c "mklink /J \"$(cygpath -w "$adapter" 2>/dev/null || echo "$adapter")\" \"$(cygpath -w "$abs_canon" 2>/dev/null || echo "$abs_canon")\"" >/dev/null 2>&1; then
      printf 'adapter-junction %s\n' "$adapter"
      return 0
    fi
    if ln -s "$rel" "$adapter" 2>/dev/null; then
      printf 'adapter-symlink %s\n' "$adapter"
      return 0
    fi
    skill_place_copy_tree "$canon" "$adapter"
    printf 'adapter-copy %s\n' "$adapter"
    return 0
  fi

  ln -sfn "$rel" "$adapter"
  printf 'adapter-symlink %s -> %s\n' "$adapter" "$rel"
}

SKILL_PLACE_TRASH_STAMP=""
SKILL_PLACE_MOVED=0

skill_place_trash_stamp() {
  if [[ -z "$SKILL_PLACE_TRASH_STAMP" ]]; then
    SKILL_PLACE_TRASH_STAMP="$(date +%Y%m%d-%H%M%S)"
  fi
  printf '%s\n' "$SKILL_PLACE_TRASH_STAMP"
}

skill_place_move_to_trash() {
  local scope="$1" base="$2" name="$3" root_id="$4" path="$5"
  local trash dest
  trash="$(skill_place_trash_root "$scope" "$base")/$(skill_place_trash_stamp)/$root_id"
  mkdir -p "$trash"
  dest="$trash/$name"
  if [[ -e "$dest" || -L "$dest" ]]; then
    dest="$trash/${name}.$(date +%H%M%S).$$"
  fi
  mv "$path" "$dest"
  SKILL_PLACE_MOVED=$((SKILL_PLACE_MOVED + 1))
  printf 'moved %s -> %s\n' "$path" "$dest"
}

skill_place_promote_legacy_if_needed() {
  local scope="$1" base="$2" name="$3"
  local canon
  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"
  if skill_place_canonical_ok "$canon" "$name"; then
    return 0
  fi
  if [[ -e "$canon" || -L "$canon" ]]; then
    # Occupied by a foreign path: do not overwrite.
    return 0
  fi

  local newest="" newest_m=0 line id root path m
  while IFS= read -r line; do
    id="${line%%|*}"
    root="${line#*|}"
    [[ "$id" == "agents" ]] && continue
    path="$root/$name"
    if [[ -d "$path" && ! -L "$path" ]] && skill_place_owned "$path" "$name" "$canon"; then
      m="$(skill_place_mtime "$path")"
      if [[ -z "$newest" || "$m" -ge "$newest_m" ]]; then
        newest="$path"
        newest_m="$m"
      fi
    fi
  done < <(skill_place_roots "$scope" "$base")

  if [[ -n "$newest" ]]; then
    mkdir -p "$(dirname "$canon")"
    mv "$newest" "$canon"
    printf 'promoted %s -> %s\n' "$newest" "$canon"
  fi
}

skill_place_sweep_legacy() {
  # Move owned leftovers without promoting into canonical. Used to clear
  # project-scope residue during a global install/upgrade.
  local name="$1" scope="$2" base="$3"
  local canon line id root path
  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"

  while IFS= read -r line; do
    id="${line%%|*}"
    root="${line#*|}"
    path="$root/$name"
    [[ "$id" == "agents" ]] && continue
    [[ -e "$path" || -L "$path" ]] || continue
    if skill_place_claude_dir_is_agents "$scope" "$base" && [[ "$id" == "claude" ]]; then
      continue
    fi
    if [[ "$id" == "claude" ]] && skill_place_adapter_ok "$path" "$canon"; then
      continue
    fi
    if skill_place_owned "$path" "$name" "$canon"; then
      skill_place_move_to_trash "$scope" "$base" "$name" "$id" "$path"
    fi
  done < <(skill_place_roots "$scope" "$base")
}

skill_place_cleanup_legacy() {
  local name="$1" scope="$2" base="$3"
  local canon adapter line id root path
  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"
  adapter="$(skill_place_claude_skills_dir "$scope" "$base")/$name"

  skill_place_promote_legacy_if_needed "$scope" "$base" "$name"

  while IFS= read -r line; do
    id="${line%%|*}"
    root="${line#*|}"
    path="$root/$name"
    [[ "$id" == "agents" ]] && continue
    [[ -e "$path" || -L "$path" ]] || continue

    if skill_place_claude_dir_is_agents "$scope" "$base" && [[ "$id" == "claude" ]]; then
      # Never delete through a .claude/skills -> .agents/skills link.
      continue
    fi

    if [[ "$id" == "claude" ]] && skill_place_adapter_ok "$path" "$canon"; then
      continue
    fi

    if skill_place_owned "$path" "$name" "$canon"; then
      skill_place_move_to_trash "$scope" "$base" "$name" "$id" "$path"
    fi
  done < <(skill_place_roots "$scope" "$base")
}

skill_place_install() {
  local name="$1" src="$2" scope="$3" base="$4"
  local canon
  if [[ ! -f "$src/SKILL.md" ]]; then
    echo "ERROR: source missing SKILL.md: $src" >&2
    return 1
  fi
  local fm
  fm="$(skill_place_frontmatter_name "$src/SKILL.md" 2>/dev/null || true)"
  if [[ "$fm" != "$name" ]]; then
    echo "ERROR: source frontmatter name '$fm' does not match --name $name" >&2
    return 1
  fi

  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"
  mkdir -p "$(dirname "$canon")"

  if [[ -e "$canon" || -L "$canon" ]]; then
    if skill_place_is_link "$canon"; then
      skill_place_remove_link_only "$canon"
    elif skill_place_canonical_ok "$canon" "$name" || skill_place_owned "$canon" "$name" "$canon"; then
      rm -rf "$canon"
    elif [[ -d "$canon" ]]; then
      echo "ERROR: canonical path is foreign; refusing to overwrite: $canon" >&2
      return 1
    else
      rm -f "$canon"
    fi
  fi

  skill_place_copy_tree "$src" "$canon"
  skill_place_cleanup_legacy "$name" "$scope" "$base"
  skill_place_ensure_adapter "$scope" "$base" "$name"
}

skill_place_uninstall() {
  local name="$1" scope="$2" base="$3"
  local canon adapter line id root path
  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"
  adapter="$(skill_place_claude_skills_dir "$scope" "$base")/$name"

  # Adapter first, link-only, and never through a skills-dir alias.
  if ! skill_place_claude_dir_is_agents "$scope" "$base"; then
    if [[ -e "$adapter" || -L "$adapter" ]]; then
      if skill_place_is_link "$adapter"; then
        if skill_place_owned "$adapter" "$name" "$canon" || skill_place_adapter_ok "$adapter" "$canon"; then
          skill_place_remove_link_only "$adapter"
          printf 'removed adapter %s\n' "$adapter"
        fi
      elif skill_place_owned "$adapter" "$name" "$canon"; then
        rm -rf "$adapter"
        printf 'removed adapter copy %s\n' "$adapter"
      fi
    fi
  fi

  while IFS= read -r line; do
    id="${line%%|*}"
    root="${line#*|}"
    path="$root/$name"
    [[ "$id" == "agents" || "$id" == "claude" ]] && continue
    [[ -e "$path" || -L "$path" ]] || continue
    if skill_place_owned "$path" "$name" "$canon"; then
      if skill_place_is_link "$path"; then
        skill_place_remove_link_only "$path"
      else
        rm -rf "$path"
      fi
      printf 'removed legacy %s\n' "$path"
    fi
  done < <(skill_place_roots "$scope" "$base")

  if [[ -e "$canon" || -L "$canon" ]]; then
    if skill_place_owned "$canon" "$name" "$canon" || skill_place_canonical_ok "$canon" "$name"; then
      if skill_place_is_link "$canon"; then
        skill_place_remove_link_only "$canon"
      else
        rm -rf "$canon"
      fi
      printf 'removed canonical %s\n' "$canon"
    fi
  fi
}

# Findings collected as "kind|path|detail"
SKILL_PLACE_FINDINGS=()

skill_place_add_finding() {
  SKILL_PLACE_FINDINGS+=("$1|$2|$3")
}

skill_place_path_present() {
  local p="$1"
  [[ -e "$p" || -L "$p" ]]
}

skill_place_visible_copy() {
  # A harness "sees" a skill if the folder exists (real or resolvable link) with SKILL.md
  local p="$1"
  if skill_place_is_link "$p"; then
    local resolved
    resolved="$(skill_place_resolve_link "$p" 2>/dev/null || true)"
    [[ -n "$resolved" && -f "$resolved/SKILL.md" ]]
    return $?
  fi
  [[ -f "$p/SKILL.md" ]]
}

skill_place_doctor_scan() {
  local name="$1" scope="$2" base="$3"
  SKILL_PLACE_FINDINGS=()
  local canon adapter line id root path
  canon="$(skill_place_canonical_dir "$scope" "$base" "$name")"
  adapter="$(skill_place_claude_skills_dir "$scope" "$base")/$name"

  if skill_place_canonical_ok "$canon" "$name"; then
    skill_place_add_finding "canonical-ok" "$canon" "real copy"
  elif [[ -e "$canon" || -L "$canon" ]]; then
    if skill_place_is_foreign "$canon" "$name" "$canon"; then
      skill_place_add_finding "foreign" "$canon" "canonical path occupied by a foreign folder"
    else
      skill_place_add_finding "canonical-bad" "$canon" "canonical path is not a real owned copy"
    fi
  else
    skill_place_add_finding "canonical-missing" "$canon" "no canonical copy"
  fi

  if skill_place_claude_dir_is_agents "$scope" "$base"; then
    skill_place_add_finding "adapter-skip" "$(skill_place_claude_skills_dir "$scope" "$base")" ".claude/skills resolves to .agents/skills"
  elif skill_place_path_present "$adapter"; then
    if skill_place_adapter_ok "$adapter" "$canon"; then
      skill_place_add_finding "adapter-ok" "$adapter" "Claude adapter"
    elif skill_place_is_link "$adapter"; then
      local resolved
      resolved="$(skill_place_resolve_link "$adapter" 2>/dev/null || true)"
      if [[ -z "$resolved" || ! -e "$resolved" ]]; then
        if skill_place_owned "$adapter" "$name" "$canon"; then
          skill_place_add_finding "broken-link" "$adapter" "Claude adapter target missing"
        else
          skill_place_add_finding "foreign" "$adapter" "broken link not owned"
        fi
      elif skill_place_owned "$adapter" "$name" "$canon"; then
        skill_place_add_finding "redundant-link" "$adapter" "link does not resolve to canonical"
      else
        skill_place_add_finding "foreign" "$adapter" "link target is not this skill"
      fi
    elif skill_place_owned "$adapter" "$name" "$canon"; then
      skill_place_add_finding "legacy-copy" "$adapter" "Claude real copy; expected adapter symlink"
    else
      skill_place_add_finding "foreign" "$adapter" "different frontmatter name or no SKILL.md"
    fi
  elif skill_place_canonical_ok "$canon" "$name" && skill_place_claude_present "$scope" "$base"; then
    skill_place_add_finding "adapter-missing" "$adapter" "Claude present but adapter missing"
  fi

  while IFS= read -r line; do
    id="${line%%|*}"
    root="${line#*|}"
    path="$root/$name"
    [[ "$id" == "agents" || "$id" == "claude" ]] && continue
    skill_place_path_present "$path" || continue

    if skill_place_is_foreign "$path" "$name" "$canon"; then
      skill_place_add_finding "foreign" "$path" "different frontmatter name or no SKILL.md"
      continue
    fi

    if skill_place_is_link "$path"; then
      local resolved
      resolved="$(skill_place_resolve_link "$path" 2>/dev/null || true)"
      if [[ -z "$resolved" || ! -e "$resolved" ]]; then
        skill_place_add_finding "broken-link" "$path" "owned broken link"
      else
        skill_place_add_finding "redundant-link" "$path" "owned link outside canonical"
      fi
    else
      if skill_place_canonical_ok "$canon" "$name"; then
        skill_place_add_finding "duplicate-copy" "$path" "owned copy outside canonical"
      else
        skill_place_add_finding "legacy-copy" "$path" "owned copy; canonical missing or incomplete"
      fi
      # Known historical dests also tagged legacy-copy for upgrade reports.
      case "$id" in
        grok|gemini-config|gemini-agy-cli|fx)
          skill_place_add_finding "legacy-copy" "$path" "historical installer destination"
          ;;
      esac
    fi
  done < <(skill_place_roots "$scope" "$base")

  skill_place_doctor_double_load "$name" "$scope" "$base"
}

skill_place_count_visible() {
  local name="$1"
  shift
  local n=0 p
  for p in "$@"; do
    if skill_place_visible_copy "$p/$name"; then
      n=$((n + 1))
    fi
  done
  printf '%s\n' "$n"
}

skill_place_doctor_double_load() {
  local name="$1" scope="$2" base="$3"
  local home agents claude grok fx cursor opencode oc_cfg gem_cfg gem_cli
  home="$(skill_place_home)"
  if [[ "$scope" == "global" ]]; then
    agents="$home/.agents/skills"
    claude="$(skill_place_claude_home)/skills"
    grok="$(skill_place_grok_home)/skills"
    fx="$(skill_place_fx_home)/skills"
    cursor="$home/.cursor/skills"
    opencode="$home/.opencode/skills"
    oc_cfg="$(skill_place_opencode_config)/skills"
    gem_cfg="$home/.gemini/config/skills"
    gem_cli="$home/.gemini/antigravity-cli/skills"
  else
    agents="$base/.agents/skills"
    claude="$base/.claude/skills"
    grok="$base/.grok/skills"
    fx="$base/.fx/skills"
    cursor="$base/.cursor/skills"
    opencode="$base/.opencode/skills"
    oc_cfg="$base/.opencode/skills"
    gem_cfg="$base/.gemini/skills"
    gem_cli="$base/.gemini/skills"
  fi

  local n
  n="$(skill_place_count_visible "$name" "$fx" "$agents")"
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "fx" "error: two or more copies; \$name loads neither"
  fi

  n="$(skill_place_count_visible "$name" "$(skill_place_codex_home)/skills" "$agents")"
  if [[ "$scope" != "global" ]]; then
    n="$(skill_place_count_visible "$name" "$base/.codex/skills" "$agents")"
  fi
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "codex" "both copies can appear"
  fi

  # Canonical + Claude adapter is the intended clean layout. Extra roots fail.
  n="$(skill_place_count_visible "$name" "$grok" "$agents" "$cursor")"
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "grok" "warn: precedence picks one"
  elif skill_place_visible_copy "$claude/$name" && skill_place_visible_copy "$agents/$name"; then
    skill_place_add_finding "double-load-unverified" "grok" "Claude adapter visibility is possible, unverified"
  fi

  n="$(skill_place_count_visible "$name" "$opencode" "$oc_cfg" "$agents")"
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "opencode" "warn: precedence picks one"
  elif skill_place_visible_copy "$claude/$name" && skill_place_visible_copy "$agents/$name"; then
    skill_place_add_finding "double-load-unverified" "opencode" "Claude adapter visibility is possible, unverified"
  fi

  n="$(skill_place_count_visible "$name" "$cursor" "$agents")"
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "agents-window" "warn: precedence picks one"
  elif skill_place_visible_copy "$claude/$name" && skill_place_visible_copy "$agents/$name"; then
    skill_place_add_finding "double-load-unverified" "agents-window" "Claude adapter visibility is possible, unverified"
  fi

  if [[ "$scope" == "global" ]]; then
    n="$(skill_place_count_visible "$name" "$home/.copilot/skills" "$agents")"
  else
    n="$(skill_place_count_visible "$name" "$base/.github/skills" "$agents")"
  fi
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "copilot" "warn: precedence picks one"
  elif skill_place_visible_copy "$claude/$name" && skill_place_visible_copy "$agents/$name"; then
    skill_place_add_finding "double-load-unverified" "copilot" "Claude adapter visibility is possible, unverified"
  fi

  n="$(skill_place_count_visible "$name" "$gem_cfg" "$gem_cli" "$agents")"
  if [[ "$n" -ge 2 ]]; then
    skill_place_add_finding "double-load" "antigravity" "warn: precedence picks one"
  fi
}

skill_place_finding_is_clean_ok() {
  case "$1" in
    canonical-ok|adapter-ok|adapter-skip|double-load-unverified) return 0 ;;
  esac
  return 1
}

skill_place_doctor_print() {
  local json="$1"
  local f kind path detail first=1
  if [[ "$json" -eq 1 ]]; then
    printf '{'
    printf '"contract":"%s",' "$SKILL_PLACE_CONTRACT"
    printf '"findings":['
    for f in "${SKILL_PLACE_FINDINGS[@]+"${SKILL_PLACE_FINDINGS[@]}"}"; do
      kind="${f%%|*}"
      rest="${f#*|}"
      path="${rest%%|*}"
      detail="${rest#*|}"
      if [[ "$first" -eq 1 ]]; then first=0; else printf ','; fi
      printf '{"kind":"%s","path":"%s","detail":"%s"}' "$kind" "$path" "$detail"
    done
    printf ']}\n'
    return 0
  fi
  if [[ "${#SKILL_PLACE_FINDINGS[@]}" -eq 0 ]]; then
    echo "doctor: clean"
    return 0
  fi
  for f in "${SKILL_PLACE_FINDINGS[@]}"; do
    kind="${f%%|*}"
    rest="${f#*|}"
    path="${rest%%|*}"
    detail="${rest#*|}"
    printf '%s: %s (%s)\n' "$kind" "$path" "$detail"
  done
}

skill_place_doctor_has_findings() {
  local f kind
  for f in "${SKILL_PLACE_FINDINGS[@]+"${SKILL_PLACE_FINDINGS[@]}"}"; do
    kind="${f%%|*}"
    if ! skill_place_finding_is_clean_ok "$kind"; then
      return 0
    fi
  done
  return 1
}

skill_place_doctor() {
  local name="$1" scope="$2" base="$3" json="$4" fix="$5"
  skill_place_doctor_scan "$name" "$scope" "$base"
  skill_place_doctor_print "$json"

  if [[ "$fix" -eq 1 ]]; then
    skill_place_promote_legacy_if_needed "$scope" "$base" "$name"
    skill_place_cleanup_legacy "$name" "$scope" "$base"
    skill_place_ensure_adapter "$scope" "$base" "$name"
    skill_place_doctor_scan "$name" "$scope" "$base"
    if [[ "$json" -eq 1 ]]; then
      echo "doctor-after-fix:"
      skill_place_doctor_print 1
    else
      echo "doctor after --fix:"
      skill_place_doctor_print 0
    fi
  fi

  if skill_place_doctor_has_findings; then
    return 1
  fi
  return 0
}

skill_place_parse_scope() {
  # sets SKILL_PLACE_SCOPE SKILL_PLACE_BASE from args after verb flags already stripped? 
  :
}

skill_place_main() {
  local verb="${1:-}"
  shift || true
  local name="" src="" scope="global" base="" json=0 fix=0
  local saw_global=0 saw_project=0

  if [[ -z "$verb" || "$verb" == "-h" || "$verb" == "--help" ]]; then
    skill_place_usage
    return 2
  fi

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --name) name="${2:-}"; shift 2 ;;
      --src) src="${2:-}"; shift 2 ;;
      --global) scope="global"; saw_global=1; shift ;;
      --project) scope="project"; base="${base:-$PWD}"; saw_project=1; shift ;;
      --root)
        scope="project"
        base="${2:-}"
        saw_project=1
        shift 2
        ;;
      --json) json=1; shift ;;
      --fix) fix=1; shift ;;
      *)
        echo "ERROR: unknown argument: $1" >&2
        skill_place_usage >&2
        return 2
        ;;
    esac
  done

  if [[ -z "$name" ]]; then
    echo "ERROR: --name is required" >&2
    return 2
  fi
  if [[ "$saw_global" -eq 1 && "$saw_project" -eq 1 ]]; then
    echo "ERROR: use only one of --global, --project, --root" >&2
    return 2
  fi
  if [[ "$scope" == "project" ]]; then
    base="${base:-$PWD}"
    if [[ ! -d "$base" ]]; then
      echo "ERROR: project root does not exist: $base" >&2
      return 2
    fi
    base="$(cd -P "$base" && pwd)"
  else
    base="$(skill_place_home)"
  fi

  case "$verb" in
    install)
      if [[ -z "$src" || ! -d "$src" ]]; then
        echo "ERROR: install requires --src DIR" >&2
        return 2
      fi
      skill_place_install "$name" "$src" "$scope" "$base"
      ;;
    cleanup_legacy)
      skill_place_cleanup_legacy "$name" "$scope" "$base"
      ;;
    sweep_legacy)
      skill_place_sweep_legacy "$name" "$scope" "$base"
      ;;
    doctor)
      skill_place_doctor "$name" "$scope" "$base" "$json" "$fix"
      ;;
    uninstall)
      skill_place_uninstall "$name" "$scope" "$base"
      ;;
    *)
      echo "ERROR: unknown verb: $verb" >&2
      skill_place_usage >&2
      return 2
      ;;
  esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  skill_place_main "$@"
  exit $?
fi
