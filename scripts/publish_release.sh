#!/usr/bin/env bash
# Builds, signs and publishes the version in project.yml. Only for the holder of the Sparkle key.
#
#   ./scripts/publish_release.sh            # build, sign, publish the GitHub release, update appcast.xml
#   ./scripts/publish_release.sh --dry-run  # everything except publishing and pushing
#   REMOTE=upstream ./scripts/publish_release.sh   # if your remote for wenujacodes/GitStreak isn't "origin"
#
# Needs: Xcode 26+, xcodegen, gh (logged in, write access), and on main the release commit
# (version bump + scripts/release_notes/<version>.md and .html).
#
# Order matters: the GitHub release (with the ZIP) goes up first, then appcast.xml is pushed to
# main. Installed copies read appcast.xml from main and install updates automatically, so the
# download must exist before they see the new entry.
set -euo pipefail

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1

cd "$(dirname "${BASH_SOURCE[0]}")/.."
REPO="wenujacodes/GitStreak"
REMOTE="${REMOTE:-origin}"

VERSION=$(sed -n 's/^ *MARKETING_VERSION: *"\([^"]*\)".*/\1/p' project.yml | head -1)
BUILD=$(sed -n 's/^ *CURRENT_PROJECT_VERSION: *\([0-9]*\)/\1/p' project.yml | head -1)
PUBLIC_KEY=$(sed -n 's/^ *SUPublicEDKey: *"\([^"]*\)".*/\1/p' project.yml | head -1)
TAG="v${VERSION}"
NOTES_MD="scripts/release_notes/${VERSION}.md"
NOTES_HTML="scripts/release_notes/${VERSION}.html"
ZIP="build/GitStreak-${TAG}.zip"
DMG="build/GitStreak-${TAG}.dmg"
SPARKLE_BIN="build/SourcePackages/artifacts/sparkle/Sparkle/bin"

fail() { echo "error: $*" >&2; exit 1; }

echo "==> GitStreak ${VERSION} (build ${BUILD})"
[[ -n "$VERSION" && -n "$BUILD" && -n "$PUBLIC_KEY" ]] || fail "could not read version, build or SUPublicEDKey from project.yml"
[[ -f "$NOTES_MD" && -f "$NOTES_HTML" ]] || fail "missing $NOTES_MD or $NOTES_HTML"
[[ "$(git rev-parse --abbrev-ref HEAD)" == "main" ]] || fail "run this on main"
[[ -z "$(git status --porcelain)" ]] || fail "working tree is not clean"
git remote get-url "$REMOTE" 2>/dev/null | grep -q "wenujacodes/GitStreak" || fail "remote '$REMOTE' is not ${REPO} (set REMOTE=...)"
git fetch -q "$REMOTE" main
[[ "$(git rev-parse HEAD)" == "$(git rev-parse FETCH_HEAD)" ]] || fail "main is not the same as ${REMOTE}/main: pull or push first"
grep -q "sparkle:shortVersionString=\"${VERSION}\"" appcast.xml && fail "appcast.xml already has ${VERSION}"
if gh release view "$TAG" -R "$REPO" >/dev/null 2>&1; then fail "release $TAG already exists"; fi

# Installed copies only accept updates signed with the key matching SUPublicEDKey.
# A different key would make every user's update fail, so check before anything else.
echo "==> Checking the Sparkle signing key"
xcodegen generate >/dev/null
xcodebuild -resolvePackageDependencies -project GitStreak.xcodeproj -scheme GitStreak -derivedDataPath build >/dev/null
LOCAL_KEY=$("$SPARKLE_BIN/generate_keys" -p 2>/dev/null | tail -1 || true)
[[ "$LOCAL_KEY" == "$PUBLIC_KEY" ]] || fail "this Mac's Sparkle key (${LOCAL_KEY:-none}) is not the app's key ($PUBLIC_KEY). Do not publish."

echo "==> Building and packaging"
./scripts/package_release.sh
[[ -f "$ZIP" && -f "$DMG" ]] || fail "missing $ZIP or $DMG"

SIGNATURE_LINE=$("$SPARKLE_BIN/sign_update" "$ZIP")
SIGNATURE=$(sed -n 's/.*sparkle:edSignature="\([^"]*\)".*/\1/p' <<<"$SIGNATURE_LINE")
LENGTH=$(sed -n 's/.*length="\([0-9]*\)".*/\1/p' <<<"$SIGNATURE_LINE")
[[ -n "$SIGNATURE" && "$LENGTH" == "$(stat -f%z "$ZIP")" ]] || fail "could not sign $ZIP: $SIGNATURE_LINE"
"$SPARKLE_BIN/sign_update" --verify "$ZIP" "$SIGNATURE" >/dev/null || fail "signature does not verify"
echo "    signed, ${LENGTH} bytes"

if [[ $DRY_RUN == 1 ]]; then
  echo "==> Dry run: not publishing. Artifacts: $DMG, $ZIP"
  exit 0
fi

echo "==> Publishing GitHub release ${TAG}"
gh release create "$TAG" -R "$REPO" --target "$(git rev-parse HEAD)" \
  --title "GitStreak ${VERSION}" --notes-file "$NOTES_MD" "$DMG" "$ZIP"

echo "==> Adding ${VERSION} to appcast.xml"
python3 scripts/update_appcast.py appcast.xml "$VERSION" "$BUILD" \
  "https://github.com/${REPO}/releases/download/${TAG}/GitStreak-${TAG}.zip" \
  "$LENGTH" "$SIGNATURE" "$(cat "$NOTES_HTML")"
git add appcast.xml
git commit -m "release: appcast for ${VERSION} (build ${BUILD})"
git push "$REMOTE" main

echo "==> Done: https://github.com/${REPO}/releases/tag/${TAG}"
echo "    Installed copies will update within about an hour (SUScheduledCheckInterval)."
