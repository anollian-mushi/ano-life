#!/usr/bin/env bash
# Signed ad hoc, so the simulator grants the App Group that widgets need.
# Runs the AnoCore package tests, then the app's unit and UI tests on a simulator.
set -euo pipefail
cd "$(dirname "$0")/.."

DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 17,OS=latest}"
RESULTS="${RESULTS:-build/TestResults.xcresult}"

# SUITE limits the run, for example "AnoLifeTests" or several names of the form
# "AnoLifeUITests/AnoLifeUITests/testEveryTabOpens" separated by spaces.
ONLY=()
for name in ${SUITE:-}; do ONLY+=("-only-testing:$name"); done

if [ -z "${SUITE:-}" ] || [ "${SUITE:-}" = AnoLifeTests ]; then swift test --package-path ios/AnoCore; fi

mkdir -p build

# Records how busy the machine is and what the app is doing, to explain slow or stuck tests.
# Every command has a time limit, so the recorder itself cannot get stuck.
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
(
  while sleep 15; do
    {
      echo "== $(date +%T) load $(sysctl -n vm.loadavg)"
      limit 10 ps -Aro %cpu,comm | sed -n 2,6p
    } >> build/activity.log 2>&1 || true
    for pid in $(pgrep -x AnoLife || true); do
      limit 30 sample "$pid" 1 -file "build/sample-$(date +%H%M%S).txt" >/dev/null 2>&1 || echo "sample failed" >> build/activity.log
    done
  done
) &
WATCHER=$!
trap 'kill $WATCHER 2>/dev/null || true' EXIT

rm -rf "$RESULTS"
xcodebuild test \
  -project ios/AnoLife.xcodeproj \
  -scheme "${SCHEME:-AnoLife}" \
  -destination "$DESTINATION" \
  ${ONLY[@]+"${ONLY[@]}"} \
  -derivedDataPath build/DerivedData \
  -resultBundlePath "$RESULTS" \
  -collect-test-diagnostics never \
  CODE_SIGN_IDENTITY=- \
  2>&1 | tee build/test.log
