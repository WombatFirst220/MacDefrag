#!/bin/zsh
# Print the CHANGELOG.md entry of one version — the text for the GitHub
# release notes. Exits with an error if the version has no (or an empty) entry.
#
# Usage:  scripts/release-notes.sh [version]
#         (default: the version currently set in the Xcode project)

set -euo pipefail

ROOT="${0:A:h:h}"
CHANGELOG="$ROOT/CHANGELOG.md"
PBXPROJ="$ROOT/MacDefrag.xcodeproj/project.pbxproj"

VERSION="${1:-$(sed -nE 's/^[[:space:]]*MARKETING_VERSION = "?([^";]+)"?;/\1/p' "$PBXPROJ" | head -1)}"

[[ -f "$CHANGELOG" ]] || { print -u2 "Error: $CHANGELOG not found."; exit 1 }

# Everything between "## [VERSION]" and the next "## [" heading.
NOTES="$(awk -v v="$VERSION" '
  index($0, "## [") == 1 { inside = (index($0, "## [" v "]") == 1); next }
  inside' "$CHANGELOG")"

if [[ -z "${NOTES//[[:space:]]/}" ]]; then
  print -u2 "Error: CHANGELOG.md has no entry for version $VERSION."
  print -u2 "Describe the changes under \"## [Unreleased]\" in CHANGELOG.md and set new"
  print -u2 "versions with scripts/bump-version.sh, not by hand in Xcode."
  print -u2 "If $VERSION was already set by hand, add a line \"## [$VERSION] - $(date +%Y-%m-%d)\""
  print -u2 "right below \"## [Unreleased]\" in CHANGELOG.md."
  exit 1
fi

# Drop leading blank lines ($(…) above already dropped the trailing ones).
print -r -- "$NOTES" | awk 'NF { started = 1 } started'
