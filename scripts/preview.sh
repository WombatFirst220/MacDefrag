#!/bin/zsh
# Smoke test for a release: unpack the release ZIP like a user would, check
# Gatekeeper accepts it, then load the screen saver and render every theme
# (System-Settings preview size and full screen), the boot screen and the settings
# sheet to PNG files, and check when the boot screen appears.
#
# Usage:  scripts/preview.sh [path/to/MacDefrag.saver.zip]
#         (default: build/release/MacDefrag.saver.zip from notarize.sh)
# Result: build/preview/*.png — nothing is installed, no sound is played.

set -euo pipefail

ROOT="${0:A:h:h}"
ZIP="${1:-$ROOT/build/release/MacDefrag.saver.zip}"
OUT="$ROOT/build/preview"
[[ -f "$ZIP" ]] || { print -u2 "Error: $ZIP not found (run scripts/notarize.sh first)"; exit 1 }

rm -rf "$OUT"
mkdir -p "$OUT/unpacked"
ditto -x -k "$ZIP" "$OUT/unpacked"
SAVER="$OUT/unpacked/MacDefrag.saver"

# Pretend it was downloaded from the internet, then ask Gatekeeper.
xattr -w com.apple.quarantine "0081;$(printf %x $(date +%s));Safari;" "$SAVER"
print "==> Gatekeeper"
spctl --assess --type install --verbose=2 "$SAVER"
xcrun stapler validate "$SAVER"

print "==> Rendering"
swiftc -O -o "$OUT/SaverPreview" "$ROOT/scripts/preview/SaverPreview.swift" \
  -framework AppKit -framework ScreenSaver
"$OUT/SaverPreview" "$SAVER" "$OUT"
