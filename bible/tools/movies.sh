#!/bin/bash
# Keep the native frame sizes, presentation rates and Rec.709 tags.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p movies
compress() {
    local input="$1" output="$2" rate="$3"
    shift 3
    "${FFMPEG:-ffmpeg}" -v error -y "$@" -i "$input" -an -c:v libx264 -crf 17 -threads 6 -preset medium \
      -pix_fmt yuv420p -maxrate "$rate" -bufsize "$rate" -movflags +faststart -g 60 \
      -colorspace bt709 -color_trc bt709 -color_primaries bt709 ".work/$output.mp4"
    mv ".work/$output.mp4" "movies/$output.mp4"
}
# This film has its own camera pass. Keep the original 600 frames and timebase.
if [[ "${1:-}" == "--texas-only" ]]; then
    compress "${2:-.work/studio/Far-West-Texas.mp4}" far-west-texas 72M
    exit
fi
if [[ "${1:-}" == "--island-only" ]]; then
    compress "${2:-.work/studio/Island-Time.mp4}" island-time 72M
    exit
fi
if [[ "${1:-}" == "--ridge-only" ]]; then
    compress "${2:-.work/studio/Blue-Ridge.mp4}" blue-ridge 72M
    exit
fi
compress .work/racefilm/Parkbound.mp4 race 62M -ss 9 -t 6
if [[ "${1:-}" == "--race-only" ]]; then exit; fi
compress .work/freestyle4k/Freestyle.mp4 freestyle 54M
for id in maple june gus pip vega dash fern riff mica kip scout rio; do
  compress ".work/studio/$id.mp4" "$id" 20M
done
