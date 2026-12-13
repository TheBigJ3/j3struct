#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v lune >/dev/null 2>&1; then
  echo "lune not found; run ./scripts/setup.sh"
  exit 1
fi

failed=0
while IFS= read -r test; do
  echo "== $test"
  if ! lune run "$test"; then
    failed=1
  fi
done < <(find tests -name "*.test.luau" | sort)

if [ "$failed" -ne 0 ]; then
  echo "tests failed"
  exit 1
fi
echo "tests passed"
