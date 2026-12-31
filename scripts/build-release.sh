#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
DERIVED="$ROOT/build/ReleaseDerivedData"
STAGE="$ROOT/build/dmg-stage"
APP="$DERIVED/Build/Products/Release/NotchFit.app"
mkdir -p "$ROOT/release" "$ROOT/build"
xcodebuild -project NotchFit.xcodeproj -scheme NotchFit -configuration Release \
  -derivedDataPath "$DERIVED" -destination 'generic/platform=macOS' \
  ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO build
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
OUT="$ROOT/release/NotchFit-v$VERSION.dmg"
/usr/bin/lipo "$APP/Contents/MacOS/NotchFit" -verify_arch arm64
/usr/bin/lipo "$APP/Contents/MacOS/NotchFit" -verify_arch x86_64
/usr/bin/codesign --verify --deep --strict "$APP"
test -s "$APP/Contents/Resources/NotchFit.icns"
cmp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$APP/Contents/Info.plist")" = "NotchFit.icns"
# Keep the original build if packaging fails. Replace a previous DMG only after verification.
rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/NotchFit.app"
cp "$ROOT/LICENSE" "$STAGE/LICENSE.txt"
cmp "$ROOT/LICENSE" "$STAGE/LICENSE.txt"
ln -s /Applications "$STAGE/Applications"
TEMP="$ROOT/build/NotchFit-v$VERSION-pending.dmg"
rm -f "$TEMP"
# Disk-image creation via a raw HFS image does not require mounting a device.
RAW="$ROOT/build/NotchFit-hybrid.dmg"
rm -f "$RAW"
/usr/bin/hdiutil makehybrid -hfs -hfs-volume-name NotchFit -o "$RAW" "$STAGE"
/usr/bin/hdiutil convert "$RAW" -format UDZO -o "$TEMP"
/usr/bin/hdiutil verify "$TEMP"
mv -f "$TEMP" "$OUT"
if [[ "${KEEP_APP:-0}" != 1 ]]; then
  rm -rf "$STAGE" "$APP"
  rm -f "$RAW"
fi
printf 'Verified DMG: %s\n' "$OUT"
