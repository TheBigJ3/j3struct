#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

DEFS="tools/types/globalTypes.d.luau"
if [ ! -f "$DEFS" ] || [ -n "$(find "$DEFS" -mtime +7 2>/dev/null)" ]; then
  mkdir -p tools/types
  curl -fsSL https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau -o "$DEFS"
fi

rojo sourcemap default.project.json -o sourcemap.json >/dev/null
output="$(luau-lsp analyze --sourcemap=sourcemap.json --definitions="$DEFS" --ignore="src/**/Net/*.luau" src 2>&1 || true)"
errors="$(printf '%s\n' "$output" | grep -E '^[^ ].*\([0-9]+,[0-9]+\): ' | grep -v '\[game/' || true)"

if [ -z "$errors" ]; then
  echo "types clean"
  exit 0
fi
printf '%s\n' "$errors"
echo "$(printf '%s\n' "$errors" | wc -l | tr -d ' ') type error(s)"
exit 1
