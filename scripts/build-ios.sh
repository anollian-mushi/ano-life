#!/usr/bin/env bash
# Archives an UNSIGNED Release build and packages it for inspection.
# The result cannot be installed on an iPhone until it is signed.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=build/output
ARCHIVE=build/AnoLife.xcarchive
rm -rf "$OUT" "$ARCHIVE" build/Payload
mkdir -p "$OUT"

xcodebuild archive \
  -project ios/AnoLife.xcodeproj \
  -scheme "${SCHEME:-AnoLife}" \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath build/DerivedData \
  CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}" \
  CODE_SIGNING_ALLOWED=NO \
  2>&1 | tee build/archive.log

APP="$ARCHIVE/Products/Applications/AnoLife.app"
test -d "$APP" || { echo "Archive does not contain AnoLife.app" >&2; exit 1; }

mkdir -p build/Payload
cp -R "$APP" build/Payload/
(cd build && zip -qry output/AnoLife-unsigned.ipa Payload)

{
  echo "Signing mode: UNSIGNED (cannot be installed on a device as is)"
  echo "Version: $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Info.plist")"
  echo "Build number: $(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$APP/Info.plist")"
  echo "Commit: $(git rev-parse HEAD)"
  echo "Xcode: $(xcodebuild -version | tr '\n' ' ')"
  echo "Date (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$OUT/Build-Information.txt"
cat "$OUT/Build-Information.txt"
