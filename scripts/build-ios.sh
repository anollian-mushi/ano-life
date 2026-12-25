#!/usr/bin/env bash
# Archives an UNSIGNED Release build and packages it for inspection.
# The result cannot be installed on an iPhone until it is signed, for example by Sideloadly.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=build/output
ARCHIVE=build/AnoLife.xcarchive
rm -rf "$OUT" "$ARCHIVE" build/Payload
mkdir -p "$OUT"

# VERSION, when given, replaces the version number of the code for this build only.
NUMBERS=(CURRENT_PROJECT_VERSION="${BUILD_NUMBER:-1}")
if [ -n "${VERSION:-}" ]; then NUMBERS+=(MARKETING_VERSION="$VERSION"); fi

xcodebuild archive \
  -project ios/AnoLife.xcodeproj \
  -scheme "${SCHEME:-AnoLife}" \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -derivedDataPath build/DerivedData \
  "${NUMBERS[@]}" \
  CODE_SIGNING_ALLOWED=NO \
  2>&1 | tee build/archive.log

APP="$ARCHIVE/Products/Applications/AnoLife.app"
test -d "$APP" || { echo "Archive does not contain AnoLife.app" >&2; exit 1; }

# Attach the entitlements with an ad hoc signature. It gives no right to install, but
# signing tools read it to learn that the app and its widgets share an App Group.
bundle_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Info.plist")
sed "s/\$(APP_BUNDLE_ID)/$bundle_id/" ios/Config/AnoLife.entitlements > build/resolved.entitlements
WIDGETS="$APP/PlugIns/AnoLifeWidgets.appex"
test -d "$WIDGETS" || { echo "Archive does not contain the widget extension" >&2; exit 1; }
for bundle in "$WIDGETS" "$APP"; do
  codesign --force --sign - --entitlements build/resolved.entitlements "$bundle"
  signed=$(codesign --display --entitlements - "$bundle" 2>&1)
  [[ "$signed" == *"group.$bundle_id"* ]] || { echo "Entitlements missing in $bundle" >&2; exit 1; }
done

mkdir -p build/Payload
cp -R "$APP" build/Payload/
(cd build && zip -qry output/AnoLife-unsigned.ipa Payload)

{
  echo "Signing mode: UNSIGNED, ad hoc entitlements only (cannot be installed on a device as is)"
  echo "Version: $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Info.plist")"
  echo "Build number: $(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$APP/Info.plist")"
  echo "Commit: $(git rev-parse HEAD)"
  echo "Xcode: $(xcodebuild -version | tr '\n' ' ')"
  echo "Date (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$OUT/Build-Information.txt"
cat "$OUT/Build-Information.txt"
