#!/bin/sh
# Export only pose curves. The artist's files and the cast mesh stay immutable.
set -eu
cd "$(dirname "$0")"
geometry="$PWD"
root="${PARKBOUND_SOURCE:-$(cd ../.. && pwd)}"
godot="${GODOT:-$root/apple/.build/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$godot" ] && [ -z "${GODOT:-}" ]; then godot=godot; fi
case "$("$godot" --version)" in
    4.5.1.*) ;;
    *) echo "Use Godot 4.5.1 to match the original driver rigs." >&2; exit 1 ;;
esac
scratch="$(mktemp -d "${TMPDIR:-/tmp}/parkbound-acting.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
cp "$root"/project.godot "$root"/maple.gd "$root"/racer_acting.gd "$root"/trail_*.gd "$root"/camp_*.gd "$geometry/export-acting.gd" "$scratch/"
cp -R "$root/materials" "$root/lighting" "$scratch/"
"$godot" --headless --path "$scratch" --script res://export-acting.gd -- "$scratch/cast-acting.bin"
test -s "$scratch/cast-acting.bin"
cp "$scratch/cast-acting.bin" "$geometry/Resources/cast-acting.bin"
