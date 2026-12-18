#!/usr/bin/env bash
# Captures iOS simulator frames while NativeTabBarUITests drives the tab bar.
# Usage: tool/ios_screenshots.sh <simulator-udid> <light|dark> <out-dir>
set -euo pipefail
SIM="$1"; MODE="$2"; OUT="$3"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$OUT"
xcrun simctl ui "$SIM" appearance "$MODE"
(cd "$ROOT/example/ios" && xcodebuild test -workspace Runner.xcworkspace -scheme Runner \
  -destination "platform=iOS Simulator,id=$SIM" -only-testing:RunnerUITests \
  > "$OUT/xcodebuild.log" 2>&1) &
TEST_PID=$!
i=0
while kill -0 "$TEST_PID" 2>/dev/null; do
  xcrun simctl io "$SIM" screenshot "$OUT/$MODE-$(printf %03d $i).png" >/dev/null 2>&1 || true
  i=$((i + 1))
  sleep 0.5
done
wait "$TEST_PID" && echo "test passed" || echo "test failed (see $OUT/xcodebuild.log)"
