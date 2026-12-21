#!/bin/sh
# Run with GODOT pointing to Godot 4.5.1. No source assets are rewritten.
set -eu
cd "$(dirname "$0")"
geometry="$PWD"
root="${PARKBOUND_SOURCE:-$(cd ../.. && pwd)}"
godot="${GODOT:-$root/apple/.build/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$godot" ] && [ -z "${GODOT:-}" ]; then godot=godot; fi
case "$("$godot" --version)" in
    4.5.1.*) ;;
    *) echo "Use Godot 4.5.1 to match the original release's part transforms." >&2; exit 1 ;;
esac
scratch="$(mktemp -d "${TMPDIR:-/tmp}/parkbound-cast.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
cp "$root"/project.godot "$root"/maple.gd "$root"/racer_acting.gd "$root"/trail_*.gd "$root"/camp_*.gd "$geometry/export-cast.gd" "$scratch/"
cp -R "$root/materials" "$root/lighting" "$scratch/"
"$godot" --headless --path "$scratch" --script res://export-cast.gd -- "$scratch/cast-poses.json" "$scratch/cast-studio.json"
test -s "$scratch/cast-poses.json"
cp "$scratch/cast-poses.json" "$geometry/Resources/cast-poses.json"
test -s "$scratch/cast-studio.json"
cp "$scratch/cast-studio.json" "$geometry/Resources/cast-studio.json"
