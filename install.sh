#!/usr/bin/env bash
# Install, update or remove the J3Struct skills.
#
#   curl -fsSL https://raw.githubusercontent.com/TheBigJ3/j3struct/main/install.sh | bash
#   ./install.sh --from ~/Desktop/J3Struct --link
#
# Options:
#   --ref REF         install a branch, tag or commit (default: main)
#   --agent NAME      install for an agent; repeatable:
#                       agents  ~/.agents/skills (Codex, Gemini CLI, Cursor, Copilot and others)
#                       claude  ~/.claude/skills (Claude Code)
#                       all     both
#   --dir PATH        install into any other skills directory; repeatable
#   --from PATH       install from a local J3Struct checkout instead of downloading
#   --link            with --from: symlink the skills to the checkout, so edits apply at once
#   --uninstall       remove the J3Struct skills
#
# Without --agent or --dir, it reuses the directories of the last install. On a first
# install it uses ~/.agents/skills, plus ~/.claude/skills when ~/.claude exists.
#
# A private repo is read with the token from GITHUB_TOKEN, or from `gh auth token`.
#
# Env: J3STRUCT_REPO   GitHub "owner/name" to install from (default: TheBigJ3/j3struct)
#      J3STRUCT_HOME   where the install record is kept (default: ~/.j3struct)
set -euo pipefail

REPO="${J3STRUCT_REPO:-TheBigJ3/j3struct}"
J3_HOME="${J3STRUCT_HOME:-$HOME/.j3struct}"
STATE="$J3_HOME/install"

die() { echo "error: $*" >&2; exit 1; }
say() { echo "j3struct: $*"; }

ref="main" from="" link=0 uninstall=0
dirs=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --ref) [[ $# -ge 2 ]] || die "--ref needs a value"; ref="$2"; shift 2 ;;
    --agent)
      [[ $# -ge 2 ]] || die "--agent needs a value"
      case "$2" in
        agents) dirs+=("$HOME/.agents/skills") ;;
        claude) dirs+=("$HOME/.claude/skills") ;;
        all) dirs+=("$HOME/.agents/skills" "$HOME/.claude/skills") ;;
        *) die "unknown agent '$2' (use agents, claude or all, or --dir PATH)" ;;
      esac
      shift 2 ;;
    --dir) [[ $# -ge 2 ]] || die "--dir needs a value"; dirs+=("$2"); shift 2 ;;
    --from) [[ $# -ge 2 ]] || die "--from needs a value"; from="$2"; shift 2 ;;
    --link) link=1; shift ;;
    --uninstall) uninstall=1; shift ;;
    -h|--help)
      if [[ -f "$0" ]]; then sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'
      else echo "see https://github.com/$REPO/blob/main/install.sh for options"; fi
      exit 0 ;;
    *) die "unknown option '$1' (see --help)" ;;
  esac
done

[[ $link -eq 0 || -n "$from" ]] || die "--link needs --from"

state_get() { [[ -f "$STATE" ]] && sed -n "s/^$1=//p" "$STATE" || true; }

is_j3struct_skill() {
  [[ -L "$1" ]] && return 0
  [[ -f "$1/SKILL.md" ]] && grep -q '^  j3struct-repo:' "$1/SKILL.md"
}

remove_skill() { if is_j3struct_skill "$1"; then rm -rf "$1"; fi; }

prev_dirs=() prev_skills=()
while IFS= read -r line; do [[ -n "$line" ]] && prev_dirs+=("$line"); done < <(state_get dir)
while IFS= read -r line; do [[ -n "$line" ]] && prev_skills+=("$line"); done < <(state_get skill)

if [[ $uninstall -eq 1 ]]; then
  [[ -f "$STATE" ]] || die "no J3Struct install recorded in $STATE"
  for d in ${prev_dirs[@]+"${prev_dirs[@]}"}; do
    for s in ${prev_skills[@]+"${prev_skills[@]}"}; do remove_skill "$d/$s"; done
  done
  rm -f "$STATE"
  say "removed J3Struct skills from: ${prev_dirs[*]:-nothing}"
  exit 0
fi

token="${GITHUB_TOKEN:-}"
if [[ -z "$token" ]] && command -v gh >/dev/null; then token="$(gh auth token 2>/dev/null || true)"; fi
gh_curl() {
  if [[ -n "$token" ]]; then curl -fsSL -H "Authorization: Bearer $token" "$@"
  else curl -fsSL "$@"; fi
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

sha=""
if [[ -n "$from" ]]; then
  [[ -d "$from" ]] || die "--from: $from is not a directory"
  src="$(cd "$from" && pwd)"
  [[ -d "$src/skills" ]] || die "$src has no skills/ directory"
  sha="$(git -C "$src" rev-parse --verify -q HEAD 2>/dev/null || echo local)"
  if [[ -n "$(git -C "$src" status --porcelain 2>/dev/null)" ]]; then sha="$sha-dirty"; fi
else
  command -v curl >/dev/null || die "curl is required"
  command -v tar >/dev/null || die "tar is required"
  json="$(gh_curl -H "Accept: application/vnd.github+json" "https://api.github.com/repos/$REPO/commits/$ref")" \
    || die "cannot read $REPO@$ref from GitHub (a private repo needs GITHUB_TOKEN or gh auth login)"
  sha="$(printf '%s\n' "$json" | sed -nE 's/^  "sha": *"([0-9a-f]{40})".*/\1/p' | head -n 1)"
  [[ -n "$sha" ]] || die "no commit found for $REPO@$ref"
  say "downloading $REPO@${sha:0:7} ($ref)"
  gh_curl "https://api.github.com/repos/$REPO/tarball/$sha" | tar -xz -C "$tmp" \
    || die "cannot download $REPO@$sha"
  src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  [[ -d "$src/skills" ]] || die "$REPO@$sha has no skills/ directory"
fi

skills=()
for d in "$src"/skills/*/; do
  [[ -f "$d/SKILL.md" ]] && skills+=("$(basename "$d")")
done
[[ ${#skills[@]} -gt 0 ]] || die "no skills found in $src/skills"

if [[ ${#dirs[@]} -eq 0 ]]; then
  if [[ ${#prev_dirs[@]} -gt 0 ]]; then
    dirs=("${prev_dirs[@]}")
  else
    dirs=("$HOME/.agents/skills")
    [[ -d "$HOME/.claude" ]] && dirs+=("$HOME/.claude/skills")
  fi
fi

abs_dirs=()
for d in "${dirs[@]}"; do
  mkdir -p "$d"
  d="$(cd "$d" && pwd)"
  case " ${abs_dirs[*]:-} " in *" $d "*) ;; *) abs_dirs+=("$d") ;; esac
done

for d in "${abs_dirs[@]}"; do
  for s in "${skills[@]}"; do
    if [[ -e "$d/$s" || -L "$d/$s" ]] && ! is_j3struct_skill "$d/$s"; then
      die "$d/$s exists and is not a J3Struct skill; move it and run this again"
    fi
    if [[ $link -eq 1 ]]; then
      rm -rf "$d/$s"
      ln -s "$src/skills/$s" "$d/$s"
    else
      rm -rf "$d/.$s.new"
      cp -R "$src/skills/$s" "$d/.$s.new"
      rm -rf "$d/$s"
      mv "$d/.$s.new" "$d/$s"
    fi
  done
  for s in ${prev_skills[@]+"${prev_skills[@]}"}; do
    case " ${skills[*]} " in *" $s "*) ;; *) remove_skill "$d/$s" ;; esac
  done
done

for d in ${prev_dirs[@]+"${prev_dirs[@]}"}; do
  case " ${abs_dirs[*]} " in *" $d "*) continue ;; esac
  for s in ${prev_skills[@]+"${prev_skills[@]}"}; do remove_skill "$d/$s"; done
  say "removed J3Struct skills from $d"
done

mkdir -p "$J3_HOME"
{
  echo "repo=$REPO"
  echo "ref=$ref"
  echo "sha=$sha"
  [[ -z "$from" ]] || echo "from=$src"
  [[ $link -eq 0 ]] || echo "link=1"
  echo "installed_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  for d in "${abs_dirs[@]}"; do echo "dir=$d"; done
  for s in "${skills[@]}"; do echo "skill=$s"; done
} > "$STATE"

mode="copied"; [[ $link -eq 0 ]] || mode="linked to $src"
say "installed ${sha:0:12} (${skills[*]}), $mode, into:"
for d in "${abs_dirs[@]}"; do echo "  $d"; done
