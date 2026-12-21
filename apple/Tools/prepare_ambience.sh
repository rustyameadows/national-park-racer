#!/bin/sh
# Recreate the three small AAC resources from Explore's original Vorbis
# loops. Needs libsndfile's sndfile-convert and the macOS system encoder.
set -eu
cd "$(dirname "$0")/.."
scratch="$(mktemp -d "${TMPDIR:-/tmp}/parkbound-air.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
mkdir -p Audio
for name in open_air leaf_air soft_rain; do
    sndfile-convert -pcm16 "../explore/$name.ogg" "$scratch/$name.wav"
    /usr/bin/afconvert -f m4af -d 'aac ' -b 144000 -q 127 "$scratch/$name.wav" "$scratch/$name.m4a"
    cp "$scratch/$name.m4a" "Audio/$name.m4a"
done
