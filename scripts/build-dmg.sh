#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

VERSION="${1:-${VERSION:-1.0.0}}"
ARCH="$(uname -m)"
BUILD_DIR="$PROJECT_ROOT/build"
APP_DIR="$BUILD_DIR/TouchClip.app"
ZIP_NAME="TouchClip-${VERSION}-${ARCH}.zip"
DMG_NAME="TouchClip-${VERSION}-${ARCH}.dmg"
ZIP_PATH="$BUILD_DIR/$ZIP_NAME"
DMG_PATH="$BUILD_DIR/$DMG_NAME"
STAGING_DIR="$BUILD_DIR/dmg-staging"

VERSION="$VERSION" "$SCRIPT_DIR/build-app.sh"

echo "Creating ZIP archive ($ZIP_NAME)..."
rm -f "$ZIP_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"

echo "Creating DMG installer ($DMG_NAME)..."
rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"
cp -R "$APP_DIR" "$STAGING_DIR/TouchClip.app"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
    -volname "TouchClip" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

rm -rf "$STAGING_DIR"

echo "Generating SHA256SUMS.txt..."
(
    cd "$BUILD_DIR"
    shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS.txt
)

echo "Packaged:"
echo "  $DMG_PATH"
echo "  $ZIP_PATH"
echo "  $BUILD_DIR/SHA256SUMS.txt"
