#!/usr/bin/env bash
# Signed ad hoc, so the simulator grants the App Group that widgets need.
# Runs the AnoCore package tests, then the app's unit and UI tests on a simulator.
set -euo pipefail
cd "$(dirname "$0")/.."

DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 17,OS=latest}"
RESULTS="${RESULTS:-build/TestResults.xcresult}"

# SUITE limits the run to AnoLifeTests or AnoLifeUITests. Without it, everything runs.
ONLY=()
if [ -n "${SUITE:-}" ]; then ONLY=("-only-testing:$SUITE"); fi

if [ "${SUITE:-}" != AnoLifeUITests ]; then swift test --package-path ios/AnoCore; fi

mkdir -p build
rm -rf "$RESULTS"
xcodebuild test \
  -project ios/AnoLife.xcodeproj \
  -scheme "${SCHEME:-AnoLife}" \
  -destination "$DESTINATION" \
  ${ONLY[@]+"${ONLY[@]}"} \
  -derivedDataPath build/DerivedData \
  -resultBundlePath "$RESULTS" \
  CODE_SIGN_IDENTITY=- \
  2>&1 | tee build/test.log
