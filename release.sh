#!/bin/sh
# ABOUTME: Cuts a GitHub release of the plugin bundle: tags the current commit
# ABOUTME: with the manifest version and attaches an installable zip.
set -e
cd "$(dirname "$0")"

BUNDLE=build.erik.ultimate-calibration
VERSION=$(python3 -c "import json; print(json.load(open('$BUNDLE/manifest.json'))['version'])")
TAG="v$VERSION"
ZIP="$BUNDLE-$TAG.zip"
# The release's text. The Marketplace shows it as this version's changelog.
NOTES="release-notes/$TAG.md"
# A version with a pre-release part (2.0.0-beta.1) is cut as a GitHub pre-release,
# which the Marketplace workflow publishes to the beta channel.
PRERELEASE=
case "$VERSION" in *-*) PRERELEASE=--prerelease ;; esac

[ -z "$(git status --porcelain)" ] || { echo "working tree not clean"; exit 1; }
[ -s "$NOTES" ] || { echo "no release notes in $NOTES"; exit 1; }
git fetch --tags --quiet
if git rev-parse "$TAG" >/dev/null 2>&1; then
    echo "tag $TAG already exists"
    exit 1
fi

rm -f "$ZIP"
zip -qr "$ZIP" "$BUNDLE" -x '*.DS_Store'
git tag "$TAG"
git push --quiet origin main "$TAG"
gh release create "$TAG" "$ZIP" --title "$TAG" $PRERELEASE --notes-file "$NOTES"
rm -f "$ZIP"
echo "released $TAG"
