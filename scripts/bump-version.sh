#!/bin/zsh
# Prepare a new version in one step:
#   - set MARKETING_VERSION (the version users see) in the Xcode project,
#   - increase CURRENT_PROJECT_VERSION (the build number) by one,
#   - turn the "Unreleased" section of CHANGELOG.md into "## [<version>] - <today>".
#
# Usage:  scripts/bump-version.sh <MAJOR.MINOR.PATCH | major | minor | patch>
#   e.g.  scripts/bump-version.sh 0.6.0
#         scripts/bump-version.sh patch      # 0.6.0 → 0.6.1
#         scripts/bump-version.sh minor      # 0.6.1 → 0.7.0
#
# Nothing is committed or tagged; review the changes with `git diff`.

set -euo pipefail

ROOT="${0:A:h:h}"
PBXPROJ="$ROOT/MacDefrag.xcodeproj/project.pbxproj"
CHANGELOG="$ROOT/CHANGELOG.md"

fail() { print -u2 "Error: $1"; exit 1 }

(( $# == 1 )) || fail "usage: scripts/bump-version.sh <MAJOR.MINOR.PATCH | major | minor | patch>"
[[ -f "$PBXPROJ" ]] || fail "$PBXPROJ not found."
[[ -f "$CHANGELOG" ]] || fail "$CHANGELOG not found."

SEMVER='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'

# ── Current state ───────────────────────────────────────────────────────────
CURRENT_VERSIONS=(${(u)${(f)"$(sed -nE 's/^[[:space:]]*MARKETING_VERSION = "?([^";]+)"?;/\1/p' "$PBXPROJ")"}})
CURRENT_BUILDS=(${(u)${(f)"$(sed -nE 's/^[[:space:]]*CURRENT_PROJECT_VERSION = "?([^";]+)"?;/\1/p' "$PBXPROJ")"}})
(( ${#CURRENT_VERSIONS} == 1 )) || fail "Debug and Release have different versions (${CURRENT_VERSIONS[*]}). Make them equal first."
(( ${#CURRENT_BUILDS} == 1 )) || fail "Debug and Release have different build numbers (${CURRENT_BUILDS[*]}). Make them equal first."
CURRENT="${CURRENT_VERSIONS[1]}"
BUILD="${CURRENT_BUILDS[1]}"
[[ "$BUILD" =~ '^[0-9]+$' ]] || fail "Build number \"$BUILD\" is not a whole number."
[[ "$CURRENT" =~ $SEMVER ]] || fail "Current version \"$CURRENT\" is not of the form MAJOR.MINOR.PATCH."
CUR=(${(s:.:)CURRENT})

# ── New version ─────────────────────────────────────────────────────────────
case "$1" in
  major) NEW="$((CUR[1] + 1)).0.0" ;;
  minor) NEW="${CUR[1]}.$((CUR[2] + 1)).0" ;;
  patch) NEW="${CUR[1]}.${CUR[2]}.$((CUR[3] + 1))" ;;
  *)
    NEW="${1#v}"
    [[ "$NEW" =~ $SEMVER ]] \
      || fail "\"$1\" is not a valid version. Use three numbers like 0.6.0 or 1.2.3 (no leading zeros), or major / minor / patch."
    ;;
esac
NEWP=(${(s:.:)NEW})

# Must be higher than the current version.
newer=0
for i in 1 2 3; do
  if (( NEWP[i] > CUR[i] )); then newer=1; break; fi
  if (( NEWP[i] < CUR[i] )); then break; fi
done
(( newer )) || fail "New version $NEW must be higher than the current version $CURRENT."

grep -qF "## [$NEW]" "$CHANGELOG" && fail "CHANGELOG.md already has a section for $NEW."

# ── Changelog: there must be something under Unreleased ─────────────────────
grep -qx '## \[Unreleased\]' "$CHANGELOG" || fail "CHANGELOG.md has no \"## [Unreleased]\" section."
UNRELEASED="$(awk '
  index($0, "## [") == 1 { inside = ($0 == "## [Unreleased]"); next }
  inside' "$CHANGELOG")"
[[ -n "${UNRELEASED//[[:space:]]/}" ]] \
  || fail "The \"Unreleased\" section of CHANGELOG.md is empty. Describe what changed in $NEW there first."

NEW_BUILD=$((BUILD + 1))
TODAY="$(date +%Y-%m-%d)"

# ── Write ───────────────────────────────────────────────────────────────────
sed -i '' -E \
  -e "s/^([[:space:]]*MARKETING_VERSION = )\"?[^\";]+\"?;/\1$NEW;/" \
  -e "s/^([[:space:]]*CURRENT_PROJECT_VERSION = )\"?[^\";]+\"?;/\1$NEW_BUILD;/" \
  "$PBXPROJ"

# Keep an empty Unreleased section on top, the dated version right below it.
awk -v v="$NEW" -v d="$TODAY" '
  $0 == "## [Unreleased]" { print; print ""; print "## [" v "] - " d; next }
  { print }' "$CHANGELOG" > "$CHANGELOG.tmp"
mv "$CHANGELOG.tmp" "$CHANGELOG"

print "Version $CURRENT → $NEW, build $BUILD → $NEW_BUILD, CHANGELOG.md dated $TODAY."
print "Next: review with 'git diff', commit, then run scripts/notarize.sh."
