#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

BLINK_VERSION="0.18.9"
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64)  ASSET="blink-macos-aarch64.tar.xz"; SHA="b3dce69c0a3467005a0097f4514e211f3733b38d5e3dc7d61dddf602095cd4b8" ;;
  Darwin-x86_64) ASSET="blink-macos-x86_64.tar.xz";  SHA="3d44bbaba0ab9972df3419260f288f5cf3fd8ed4d8d1b7df96945990009c7412" ;;
  *) echo "Unsupported platform; download Blink v$BLINK_VERSION manually into tools/bin" >&2; exit 1 ;;
esac

aftman install

if [ -x tools/bin/blink ] && [ "$(cat tools/bin/.blink-version 2>/dev/null)" = "$BLINK_VERSION" ]; then
  echo "blink $BLINK_VERSION already installed"
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://github.com/1Axen/blink/releases/download/v$BLINK_VERSION/$ASSET" -o "$tmp/$ASSET"
echo "$SHA  $tmp/$ASSET" | shasum -a 256 -c -
mkdir -p "$tmp/x" tools/bin
tar -xJf "$tmp/$ASSET" -C "$tmp/x"
install -m 0755 "$(find "$tmp/x" -type f -name blink | head -1)" tools/bin/blink
echo "$BLINK_VERSION" > tools/bin/.blink-version
echo "blink $BLINK_VERSION installed to tools/bin/blink"
