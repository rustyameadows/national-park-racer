#!/bin/sh
# Run with GODOT pointing to the 4.5.1 executable, not the .app directory.
set -eu
cd "$(dirname "$0")"
geometry="$PWD"
root="$(cd ../.. && pwd)"
godot="${GODOT:-$root/apple/.build/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$godot" ] && [ -z "${GODOT:-}" ]; then godot=godot; fi
case "$("$godot" --version)" in
    4.5.1.*) ;;
    *) echo "Use the web release's Godot 4.5.1 for matching part transforms." >&2; exit 1 ;;
esac
scratch="$(mktemp -d "${TMPDIR:-/tmp}/parkbound-pose.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
cp "$root"/project.godot "$root"/maple.gd "$root"/racer_acting.gd "$root"/trail_*.gd "$root"/camp_*.gd "$geometry/export-maple.gd" "$scratch/"
cp -R "$root/materials" "$root/lighting" "$scratch/"
"$godot" --headless --path "$scratch" --script res://export-maple.gd -- "$scratch/maple-pose.json"
test -s "$scratch/maple-pose.json"
cp "$scratch/maple-pose.json" "$geometry/Resources/maple-pose.json"
