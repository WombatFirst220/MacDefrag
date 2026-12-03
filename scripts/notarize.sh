#!/bin/zsh
# Build, sign, notarize and staple MacDefrag.saver, then pack it as a ZIP
# ready to attach to a GitHub release.
#
# Usage:  scripts/notarize.sh
# Result: build/release/MacDefrag.saver.zip (stapled, ready to upload)
#
# Requirements: Xcode, a "Developer ID Application" certificate for the
# team in scripts/notarize.conf, and an app-specific password (see conf).

set -euo pipefail

ROOT="${0:A:h:h}"
source "$ROOT/scripts/notarize.conf"

BUILD_DIR="$ROOT/build/release"
DERIVED="$BUILD_DIR/DerivedData"
SAVER="$DERIVED/Build/Products/Release/MacDefrag.saver"

step() { print -P "\n%B==> $1%b" }
fail() { print -u2 "Error: $1"; exit 1 }

# ── Version must be MAJOR.MINOR.PATCH and have a CHANGELOG.md entry ─────────
# Checked first, so nothing is built or sent to Apple for an undocumented version.
VERSION="$(sed -nE 's/^[[:space:]]*MARKETING_VERSION = "?([^";]+)"?;/\1/p' \
  "$ROOT/MacDefrag.xcodeproj/project.pbxproj" | head -1)"
[[ "$VERSION" =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] \
  || fail "Version \"$VERSION\" in the Xcode project is not of the form MAJOR.MINOR.PATCH. Set it with scripts/bump-version.sh."
RELEASE_NOTES="$("$ROOT/scripts/release-notes.sh" "$VERSION")" \
  || fail "Release stopped: version $VERSION has no entry in CHANGELOG.md (see above)."
print "Releasing version $VERSION"

# ── Credentials (password never printed) ────────────────────────────────────
# Preferred: a notarytool keychain profile (created once with
#   xcrun notarytool store-credentials "$NOTARY_PROFILE" --apple-id … --team-id …)
# so the password never appears on a command line. Fallback: app-specific
# password from the environment or the keychain item named in notarize.conf.
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
if [[ -n "$NOTARY_PROFILE" ]] && xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1; then
  NOTARY_AUTH=(--keychain-profile "$NOTARY_PROFILE")
else
  PASSWORD="${NOTARY_PASSWORD:-${SIGNALBOX_SECRET_APPLE_DEVELOPER_PROGRAM_APP_SPECIFIC_PASSWORD:-}}"
  if [[ -z "$PASSWORD" ]]; then
    PASSWORD="$(security find-generic-password -s "$KEYCHAIN_SERVICE" -a "$KEYCHAIN_ACCOUNT" -w 2>/dev/null)" \
      || fail "No credentials: set up keychain profile \"$NOTARY_PROFILE\", env NOTARY_PASSWORD or keychain item \"$KEYCHAIN_SERVICE\"."
  fi
  NOTARY_AUTH=(--apple-id "$APPLE_ID" --team-id "$TEAM_ID" --password "$PASSWORD")
fi

# ── Signing identity: newest valid Developer ID Application cert of the team ─
step "Looking for Developer ID Application certificate (team $TEAM_ID)"
IDENTITY=""
NEWEST=0
for hash in ${(f)"$(security find-identity -v -p codesigning \
    | grep "Developer ID Application: .*($TEAM_ID)" | awk '{print $2}')"}; do
  enddate="$(security find-certificate -a -Z -p -c "Developer ID Application" \
    | awk -v h="$hash" '/^SHA-1 hash:/{keep=($3==h)} keep' \
    | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)"
  [[ -z "$enddate" ]] && continue
  epoch="$(date -j -f "%b %e %T %Y %Z" "$enddate" +%s 2>/dev/null || echo 0)"
  if (( epoch > NEWEST )); then NEWEST=$epoch; IDENTITY=$hash; fi
done
[[ -n "$IDENTITY" ]] || fail "No valid \"Developer ID Application\" certificate for team $TEAM_ID in the keychain."
print "Using certificate $IDENTITY"

# ── Build (Apple silicon + Intel) ───────────────────────────────────────────
step "Building Release (arm64 + x86_64)"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
xcodebuild -project "$ROOT/MacDefrag.xcodeproj" -scheme MacDefrag \
  -destination "generic/platform=macOS" \
  -configuration Release -derivedDataPath "$DERIVED" \
  ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" DEVELOPMENT_TEAM="$TEAM_ID" \
  ENABLE_HARDENED_RUNTIME=YES OTHER_CODE_SIGN_FLAGS="--timestamp" \
  -quiet build
[[ -d "$SAVER" ]] || fail "Build product not found: $SAVER"

BUILT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$SAVER/Contents/Info.plist")"
[[ "$BUILT_VERSION" == "$VERSION" ]] || fail "Built version $BUILT_VERSION does not match project version $VERSION."
ZIP="$BUILD_DIR/MacDefrag.saver.zip"

step "Checking signature"
codesign --verify --strict --deep --verbose=2 "$SAVER"
SIGINFO="$(codesign -dvv "$SAVER" 2>&1)"
print -r -- "$SIGINFO" | grep -E "^(Authority=Developer ID|TeamIdentifier|Runtime|Timestamp)" \
  || fail "Signature details missing."
[[ "$SIGINFO" == *"Authority=Developer ID Application"* ]] || fail "Not signed with a Developer ID certificate."
[[ "$SIGINFO" == *"flags="*"(runtime)"* ]] || fail "Hardened runtime is not enabled."
lipo -archs "$SAVER/Contents/MacOS/MacDefrag"

# ── Notarize ────────────────────────────────────────────────────────────────
step "Submitting to Apple for notarization (usually a few minutes)"
SUBMIT_ZIP="$BUILD_DIR/submit.zip"
ditto -c -k --keepParent "$SAVER" "$SUBMIT_ZIP"
xcrun notarytool submit "$SUBMIT_ZIP" \
  "${NOTARY_AUTH[@]}" \
  --wait --output-format plist > "$BUILD_DIR/notary-result.plist"
STATUS="$(/usr/libexec/PlistBuddy -c 'Print :status' "$BUILD_DIR/notary-result.plist")"
SUB_ID="$(/usr/libexec/PlistBuddy -c 'Print :id' "$BUILD_DIR/notary-result.plist")"
print "Submission $SUB_ID: $STATUS"
if [[ "$STATUS" != "Accepted" ]]; then
  xcrun notarytool log "$SUB_ID" "${NOTARY_AUTH[@]}" \
    "$BUILD_DIR/notary-log.json" || true
  fail "Notarization was not accepted. See $BUILD_DIR/notary-log.json"
fi
rm -f "$SUBMIT_ZIP"

# ── Staple ticket so Gatekeeper works offline ───────────────────────────────
step "Stapling notarization ticket"
xcrun stapler staple "$SAVER"
xcrun stapler validate "$SAVER"
spctl --assess --type install --verbose=2 "$SAVER" 2>&1 || true

# ── Pack release ZIP ────────────────────────────────────────────────────────
step "Packing $ZIP"
ditto -c -k --keepParent "$SAVER" "$ZIP"
shasum -a 256 "$ZIP"

print -P "\n%BDone.%b Check it with scripts/preview.sh, then attach $ZIP to the GitHub release v$VERSION."

print -P "\n%B==> Release notes for v$VERSION%b (paste into the GitHub release)\n"
print -r -- "$RELEASE_NOTES"
