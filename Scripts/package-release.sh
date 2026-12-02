#!/bin/bash
# Builds the Release app and packages it as dist/TCPV4MAC-INTEL-v<version>.dmg and
# dist/TCPV4MAC-INTEL-v<version>.zip, then verifies both artifacts.
#
#   Scripts/package-release.sh
#
# The version comes from MARKETING_VERSION in project.yml and must match the
# built app's CFBundleShortVersionString, otherwise the script stops.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(sed -nE 's/^[[:space:]]*MARKETING_VERSION:[[:space:]]*"([^"]+)".*/\1/p' project.yml | head -1)
[ -n "$VERSION" ] || { echo "error: MARKETING_VERSION not found in project.yml" >&2; exit 1; }

echo "==> Building TCPV4MAC-INTEL $VERSION (Release)"
xcodebuild -scheme TCPV4MAC -configuration Release -derivedDataPath build clean build -quiet
APP="build/Build/Products/Release/TCPV4MAC.app"
[ -d "$APP" ] || { echo "error: $APP was not produced" >&2; exit 1; }

BUILT=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
[ "$BUILT" = "$VERSION" ] || { echo "error: app reports $BUILT but project.yml says $VERSION" >&2; exit 1; }
codesign --verify --deep --strict "$APP"

OUT="dist"
rm -rf "$OUT" && mkdir -p "$OUT"
ZIP="$OUT/TCPV4MAC-INTEL-v$VERSION.zip"
DMG="$OUT/TCPV4MAC-INTEL-v$VERSION.dmg"

echo "==> Creating $ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
[ "$(unzip -Z1 "$ZIP" | head -1)" = "TCPV4MAC.app/" ] || { echo "error: zip does not start with TCPV4MAC.app/" >&2; exit 1; }

echo "==> Creating $DMG"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/TCPV4MAC.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "TCPV4MAC-INTEL" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null

echo "==> Verifying $DMG"
hdiutil verify "$DMG" >/dev/null
MOUNT=$(mktemp -d)
hdiutil attach "$DMG" -readonly -nobrowse -mountpoint "$MOUNT" >/dev/null
trap 'hdiutil detach "$MOUNT" >/dev/null 2>&1 || true; rm -rf "$STAGE" "$MOUNT"' EXIT
MOUNTED=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$MOUNT/TCPV4MAC.app/Contents/Info.plist")
[ "$MOUNTED" = "$VERSION" ] || { echo "error: dmg contains version $MOUNTED, expected $VERSION" >&2; exit 1; }
codesign --verify --deep --strict "$MOUNT/TCPV4MAC.app"

echo "==> Done"
ls -lh "$ZIP" "$DMG"
shasum -a 256 "$ZIP" "$DMG"
