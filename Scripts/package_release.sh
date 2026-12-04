#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-1.0.0}"
RELEASE_DIR="$ROOT_DIR/build/release"
STAGING_DIR="$ROOT_DIR/build/dmg_staging"
ZIP_NAME="Snipper-${VERSION}-arm64.zip"
DMG_NAME="Snipper-${VERSION}-arm64.dmg"

"$ROOT_DIR/Scripts/build_app.sh" "$VERSION"

rm -rf "$RELEASE_DIR" "$STAGING_DIR"
mkdir -p "$RELEASE_DIR" "$STAGING_DIR"

echo "Creating $ZIP_NAME..."
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$ROOT_DIR/build/Snipper.app" "$RELEASE_DIR/$ZIP_NAME"

echo "Creating $DMG_NAME..."
/usr/bin/ditto "$ROOT_DIR/build/Snipper.app" "$STAGING_DIR/Snipper.app"
ln -s /Applications "$STAGING_DIR/Applications"
/usr/bin/hdiutil create \
    -volname "Snipper" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$RELEASE_DIR/$DMG_NAME" >/dev/null
rm -rf "$STAGING_DIR"

echo "Generating SHA256SUMS.txt..."
(
    cd "$RELEASE_DIR"
    /usr/bin/shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS.txt
)

echo "Release artifacts ready in $RELEASE_DIR:"
ls -lh "$RELEASE_DIR"
