#!/bin/bash
# Four independent races, two seats, alternate light and weather, ranger
# returns, menu overlays and the real visit camera at all 38 arrivals.
set -euo pipefail
if [[ $# -lt 2 || $# -gt 3 || ( $# == 3 && ${3:-} != --live ) ]]; then
  echo "Usage: $0 Parkbound.app new-output-folder [--live]" >&2
  exit 2
fi
app=$(cd "$1" && pwd)
mkdir -p "$2"
output=$(cd "$2" && pwd)
if [[ -n "$(ls -A "$output")" ]]; then echo "Choose an empty review folder" >&2; exit 2; fi
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export NSUnbufferedIO=YES
game="$app/Contents/MacOS/Parkbound"
review="$output/review"
codesign --verify --deep --strict "$app"
xcrun --sdk macosx swiftc -O -parse-as-library -module-cache-path apple/.build/Modules \
  apple/Tests/UHDReview.swift -o "$review"

# Record completed GPU work independently of display refresh and app focus.
"$game" --race-smoke "$output/Profile" --profile --blue-ridge --4k | tee "$output/profile.log"
MTL_DEBUG_LAYER=1 "$game" --split-smoke "$output/Split" --blue-ridge --4k | tee "$output/split.log"
MTL_DEBUG_LAYER=1 "$game" --race-smoke "$output/Stages" --stage-tour --blue-ridge --4k | tee "$output/race.log"
"$review" "$output" --blue-ridge
"$game" --race-smoke "$output/Stability" --blue-ridge --stability --4k | tee "$output/stability.log"
/usr/bin/python3 -B apple/Tests/test-stability.py "$output/Stability/stability.json" --blue-ridge --4k

for code in SHEN ABBT LINN SMKY; do
  "$game" --region-smoke "$output/$code" --district "$code" --4k --weather --stability --profile \
    --viewpoints web/gpu/parks/blue_ridge/cameras.json | tee "$output/$code.log"
  "$review" "$output/$code" --district "$code"
  /usr/bin/python3 -B apple/Tests/test-stability.py "$output/$code/stability.json" --district "$code" --4k
  "$game" --region-smoke "$output/$code-ranger" --district "$code" --4k --ranger
  "$review" "$output/$code-ranger" --frames Letter Search Found Station Returned
done
if [[ ${3:-} == --live ]]; then
  "$game" --window-smoke --blue-ridge --4k
  "$game" --pacing-smoke --blue-ridge --4k | tee "$output/race-pacing.log"
  "$game" --pacing-smoke --blue-ridge --split --4k | tee "$output/split-pacing.log"
  for code in SHEN ABBT LINN SMKY; do
    "$game" --pacing-smoke --district "$code" --4k | tee "$output/$code-pacing.log"
  done
fi
