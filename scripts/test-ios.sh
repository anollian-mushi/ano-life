#!/usr/bin/env bash
# Runs the AnoCore package tests, then the app's unit and UI tests on a simulator.
# "build" only builds, and "run" only tests what was built, so that several machines can share one build.
# Signed ad hoc, so the simulator grants the App Group that widgets need.
set -euo pipefail
cd "$(dirname "$0")/.."

DESTINATION="${DESTINATION:-platform=iOS Simulator,name=iPhone 17,OS=latest}"
MODE="${1:-all}"
RESULTS="${RESULTS:-build/TestResults.xcresult}"

# SUITE limits the run, for example "AnoLifeTests" or several names of the form
# "AnoLifeUITests/AnoLifeUITests/testEveryTabOpens" separated by spaces.
ONLY=()
for name in ${SUITE:-}; do ONLY+=("-only-testing:$name"); done

if [ -z "${SUITE:-}" ] || [ "${SUITE:-}" = AnoLifeTests ]; then swift test --package-path ios/AnoCore; fi

mkdir -p build
PROJECT=(-project ios/AnoLife.xcodeproj -scheme "${SCHEME:-AnoLife}" -derivedDataPath build/DerivedData)

if [ "$MODE" = build ]; then
  xcodebuild build-for-testing "${PROJECT[@]}" -destination 'generic/platform=iOS Simulator' \
    ARCHS="${ARCHS:-$(uname -m)}" ONLY_ACTIVE_ARCH=NO CODE_SIGN_IDENTITY=- 2>&1 | tee build/build.log
  exit
fi

ACTION=(test "${PROJECT[@]}" CODE_SIGN_IDENTITY=-)
if [ "$MODE" = run ]; then
  built=$(ls build/DerivedData/Build/Products/*.xctestrun)
  ACTION=(test-without-building -xctestrun "$built")
fi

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
xcodebuild "${ACTION[@]}" \
  -destination "$DESTINATION" \
  ${ONLY[@]+"${ONLY[@]}"} \
  -resultBundlePath "$RESULTS" \
  -collect-test-diagnostics never \
  2>&1 | tee build/test.log
