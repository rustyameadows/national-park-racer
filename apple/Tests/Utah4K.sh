#!/bin/bash
# Run from any directory. Supply a built Mac app and an output directory.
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
game="$app/Contents/MacOS/Parkbound"
bundle="$app/Contents/Resources/bundles"
review="$output/review"
codesign --verify --deep --strict "$app"
xcrun --sdk macosx swiftc -O -parse-as-library -module-cache-path apple/.build/Modules \
  apple/Tests/UHDReview.swift -o "$review"
"$game" --region-smoke "$output/Utah" --utah --4k --weather --stability --profile \
  --viewpoints geography/fieldwork/cedar-mesa/cameras.json | tee "$output/render.log"
"$review" "$output/Utah" --utah
/usr/bin/python3 -B apple/Tests/test-stability.py "$output/Utah/stability.json" --utah
if $crossings; then
  "$game" --region-smoke "$output/Crossings" --utah --4k --crossings | tee "$output/crossings.log"
  /usr/bin/python3 -B apple/Tests/test-utah-crossings.py "$bundle/VOGS-atlas.json" "$output/Crossings"
fi
MTL_DEBUG_LAYER=1 "$game" --menu-smoke "$output/Menus" --4k
"$game" --region-smoke "$output/Film" --sample-film --4k
"$review" "$output/Film"
if $live; then
  "$game" --window-smoke --utah --4k
  "$game" --window-smoke --4k
  "$game" --pacing-smoke --utah --4k --all-starts | tee "$output/presentation.log"
fi
