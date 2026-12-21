#!/bin/bash
# Drive all 33 arrivals and all three open stages from a signed Mac app.
set -euo pipefail
if [[ $# -lt 2 ]]; then
  echo "Usage: $0 Parkbound.app output [--crossings] [--live]" >&2
  exit 2
fi
app=$(cd "$1" && pwd)
mkdir -p "$2"
output=$(cd "$2" && pwd)
shift 2
crossings=false
live=false
for option in "$@"; do
  case "$option" in
    --crossings) crossings=true ;;
    --live) live=true ;;
    *) echo "Unknown option $option" >&2; exit 2 ;;
  esac
done
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export NSUnbufferedIO=YES
game="$app/Contents/MacOS/Parkbound"
bundle="$app/Contents/Resources/bundles"
review="$output/review"
codesign --verify --deep --strict "$app"
xcrun --sdk macosx swiftc -O -parse-as-library -module-cache-path apple/.build/Modules \
  apple/Tests/UHDReview.swift -o "$review"
for code in AMBO KELS ARTD; do
  "$game" --region-smoke "$output/$code" --district "$code" --4k --weather --stability --profile \
    --viewpoints web/gpu/parks/mojave/lenses.json | tee "$output/$code.log"
  "$review" "$output/$code" --district "$code"
  /usr/bin/python3 -B apple/Tests/test-stability.py "$output/$code/stability.json" --district "$code"
  if $crossings; then
    "$game" --region-smoke "$output/$code-crossings" --district "$code" --4k --crossings \
      | tee "$output/$code-crossings.log"
    /usr/bin/python3 -B apple/Tests/test-utah-crossings.py "$bundle/$code-atlas.json" "$output/$code-crossings"
  fi
done

MTL_DEBUG_LAYER=1 "$game" --race-smoke "$output/Stages" --stage-tour --4k | tee "$output/stages.log"
MTL_DEBUG_LAYER=1 "$game" --split-smoke "$output/Split" --stages --4k | tee "$output/split.log"
"$review" "$output" --stages
"$game" --race-smoke "$output/Stability" --stages --stability --4k | tee "$output/stability.log"
/usr/bin/python3 -B apple/Tests/test-stability.py "$output/Stability/stability.json" --stages --4k
if $live; then
  "$game" --window-smoke --mojave --4k
  for code in AMBO KELS ARTD; do
    "$game" --pacing-smoke --district "$code" --4k --all-starts | tee "$output/$code-pacing.log"
  done
  "$game" --pacing-smoke --stages --4k | tee "$output/stage-pacing.log"
  "$game" --pacing-smoke --stages --split --4k | tee "$output/split-pacing.log"
fi
