#!/usr/bin/env bash
# Signed ad hoc, so the simulator grants the App Group that widgets need.
# Runs the AnoCore package tests, then the app's unit and UI tests on a simulator.
set -euo pipefail
cd "$(dirname "$0")/.."

DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 17,OS=latest}"
RESULTS="${RESULTS:-build/TestResults.xcresult}"

swift test --package-path ios/AnoCore

mkdir -p build
rm -rf "$RESULTS"
xcodebuild test \
  -project ios/AnoLife.xcodeproj \
  -scheme "${SCHEME:-AnoLife}" \
  -destination "$DESTINATION" \
  -derivedDataPath build/DerivedData \
  -resultBundlePath "$RESULTS" \
  CODE_SIGN_IDENTITY=- \
  2>&1 | tee build/test.log
