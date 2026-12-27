#!/bin/bash
# Four independent races, two seats, alternate light and weather, ranger
# returns, menu overlays and the real visit camera at every arrival.
set -euo pipefail
series=--blue-ridge
park=blue_ridge
districts=(SHEN ABBT LINN SMKY)
if [[ ${1:-} == --island-time ]]; then
  shift
  series=--island-time
  park=island_time
  districts=(AKAK HILO HAVO COCR)
elif [[ ${1:-} == --big-bend ]]; then
  shift
  series=--big-bend
  park=big_bend
  districts=(BOQU CHIS ROSS ELEN)
elif [[ ${1:-} == --grand-canyon ]]; then
  shift
  series=--grand-canyon
  park=grand_canyon
  districts=(WACA BONI WUPA GRCA)
fi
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

if [[ $series == --grand-canyon ]]; then
  apple/Tests/GrandviewMusic.sh "$app/Contents/Resources"
fi
# Record completed GPU work independently of display refresh and app focus.
"$game" --race-smoke "$output/Profile" --profile "$series" --4k | tee "$output/profile.log"
MTL_DEBUG_LAYER=1 "$game" --split-smoke "$output/Split" "$series" --4k | tee "$output/split.log"
MTL_DEBUG_LAYER=1 "$game" --race-smoke "$output/Stages" --stage-tour "$series" --4k | tee "$output/race.log"
"$review" "$output" "$series"
"$game" --race-smoke "$output/Stability" "$series" --stability --4k | tee "$output/stability.log"
/usr/bin/python3 -B apple/Tests/test-stability.py "$output/Stability/stability.json" "$series" --4k

for code in "${districts[@]}"; do
  "$game" --region-smoke "$output/$code" --district "$code" --4k --weather --stability --profile \
    --viewpoints "web/gpu/parks/$park/cameras.json" | tee "$output/$code.log"
  "$review" "$output/$code" --district "$code"
  /usr/bin/python3 -B apple/Tests/test-stability.py "$output/$code/stability.json" --district "$code" --4k
  "$game" --region-smoke "$output/$code-ranger" --district "$code" --4k --ranger
  "$review" "$output/$code-ranger" --frames Letter Search Found Station Returned
  if [[ $series == --island-time || $series == --big-bend || $series == --grand-canyon ]]; then
    angles=bible/measurements/island-views.json
    if [[ $series != --island-time ]]; then angles=web/gpu/parks/$park/cameras.json; fi
    target="$output/Angles/$code"
    "$game" --region-smoke "$target" --district "$code" --4k --views-only --view-sweep --profile \
      --viewpoints "$angles" | tee "$output/$code-angles.log"
    /usr/bin/python3 -B apple/Tests/test-stability.py "$target/sweep.json" --district "$code" --view-sweep "$angles"
  fi
done
if [[ ${3:-} == --live ]]; then
  "$game" --window-smoke "$series" --4k
  "$game" --pacing-smoke "$series" --4k | tee "$output/race-pacing.log"
  "$game" --pacing-smoke "$series" --split --4k | tee "$output/split-pacing.log"
  for code in "${districts[@]}"; do
    "$game" --pacing-smoke --district "$code" --4k | tee "$output/$code-pacing.log"
  done
fi
