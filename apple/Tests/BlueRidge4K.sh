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
elif [[ ${1:-} == --california ]]; then
  shift
  series=--california
  park=california
  districts=(BALD MEND PSUR LEOC)
elif [[ ${1:-} == --grand-staircase ]]; then
  shift
  series=--grand-staircase
  park=staircase
  districts=(AMPH HOGB LCYN BURR)
elif [[ ${1:-} == --high-sierra ]]; then
  shift
  series=--high-sierra
  park=high_sierra
  districts=(SEQU KICA TIOG)
elif [[ ${1:-} == --pacific-passage ]]; then
  shift
  series=--pacific-passage
  park=pacific_passage
  districts=(DIAB DECP EBEY)
elif [[ ${1:-} == --canyon-country ]]; then
  shift
  series=--canyon-country
  park=canyon_country
  districts=(GOOS VALL MOKI NABR)
fi
if [[ $# -lt 2 || $# -gt 3 || ( $# == 3 && ${3:-} != --live && ${3:-} != --display-only ) ]]; then
  echo "Usage: $0 Parkbound.app new-output-folder [--live | --display-only]" >&2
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
display_pass() {
  "$game" --window-smoke "$series" --4k
  pacing() {
    local log="$output/$1-pacing.log"
    shift
    if [[ $series == --grand-canyon || $series == --california || $series == --grand-staircase || $series == --canyon-country || $series == --pacific-passage || $series == --high-sierra ]]; then
      # Keep every presentation for the timing strips. Show only summaries here.
      "$game" --pacing-smoke "$@" --4k --frame-times | tee "$log" | awk '!/^[0-9]+[.][0-9]+,/'
    else
      "$game" --pacing-smoke "$@" --4k | tee "$log"
    fi
  }
  pacing race "$series"
  pacing split "$series" --split
  for code in "${districts[@]}"; do
    pacing "$code" --district "$code"
  done
}
if [[ ${3:-} == --display-only ]]; then
  # Keep the GPU and resolution header with a fresh set of timestamps.
  # No dependency on pictures or timing logs from an interrupted run.
  "$game" --race-smoke "$output/Profile" --profile "$series" --4k | tee "$output/profile.log"
  display_pass
  exit
fi
xcrun --sdk macosx swiftc -O -parse-as-library -module-cache-path apple/.build/Modules \
  apple/Tests/UHDReview.swift -o "$review"

if [[ $series == --grand-canyon ]]; then
  apple/Tests/GrandviewMusic.sh "$app/Contents/Resources"
fi
# Record completed GPU work independently of display refresh and app focus.
"$game" --race-smoke "$output/Profile" --profile "$series" --4k | tee "$output/profile.log"
MTL_DEBUG_LAYER=1 "$game" --split-smoke "$output/Split" "$series" --4k | tee "$output/split.log"
if [[ $series == --pacific-passage ]]; then
  "$game" --race-smoke "$output/Crossing" --ferry-smoke --4k | tee "$output/ferry.log"
fi
if [[ $series == --canyon-country || $series == --pacific-passage || $series == --high-sierra ]]; then
  "$game" --split-smoke "$output/SplitMotion" "$series" --4k --profile | tee "$output/split-motion.log"
fi
MTL_DEBUG_LAYER=1 "$game" --race-smoke "$output/Stages" --stage-tour "$series" --4k | tee "$output/race.log"
"$review" "$output" "$series"
"$game" --race-smoke "$output/Stability" "$series" --stability --4k | tee "$output/stability.log"
/usr/bin/python3 -B apple/Tests/test-stability.py "$output/Stability/stability.json" "$series" --4k

if [[ $series == --grand-staircase ]]; then
  "$game" --race-smoke "$output/Fold" --course BURR --fold-sightline --4k | tee "$output/fold.log"
  "$review" "$output/Fold" --frames BURR-TwoTurns
  "$game" --region-smoke "$output/Dawn" --district LCYN --daybreak --4k | tee "$output/dawn.log"
  "$review" "$output/Dawn" --frames Camp Tent Above Lantern Horizon Henry Pennell Morning Pan Sunrise
elif [[ $series == --canyon-country ]]; then
  for code in GOOS NABR; do
    "$game" --region-smoke "$output/$code-Dawn" --district "$code" --daybreak --4k | tee "$output/$code-dawn.log"
    "$review" "$output/$code-Dawn" --frames Camp Tent Above Lantern Horizon Mesa Rim Morning Pan Sunrise
  done
fi
for code in "${districts[@]}"; do
  "$game" --region-smoke "$output/$code" --district "$code" --4k --weather --stability --profile \
    --viewpoints "web/gpu/parks/$park/cameras.json" | tee "$output/$code.log"
  "$review" "$output/$code" --district "$code"
  /usr/bin/python3 -B apple/Tests/test-stability.py "$output/$code/stability.json" --district "$code" --4k
  "$game" --region-smoke "$output/$code-ranger" --district "$code" --4k --ranger
  "$review" "$output/$code-ranger" --frames Letter Search Found Station Returned
  if [[ $series == --island-time || $series == --big-bend || $series == --grand-canyon || $series == --california || $series == --grand-staircase || $series == --canyon-country || $series == --pacific-passage || $series == --high-sierra ]]; then
    angles=game-guide/measurements/island-views.json
    if [[ $series != --island-time ]]; then angles=web/gpu/parks/$park/cameras.json; fi
    target="$output/Angles/$code"
    "$game" --region-smoke "$target" --district "$code" --4k --views-only --view-sweep --profile \
      --viewpoints "$angles" | tee "$output/$code-angles.log"
    /usr/bin/python3 -B apple/Tests/test-stability.py "$target/sweep.json" --district "$code" --view-sweep "$angles"
  fi
done
if [[ ${3:-} == --live ]]; then display_pass; fi
