#!/bin/bash
# Keep the native frame sizes, presentation rates and Rec.709 tags.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p movies
if [[ "${1:-}" == "--sierra-master" || "${1:-}" == "--passage-master" || "${1:-}" == "--mesa-master" || "${1:-}" == "--rim-master" || "${1:-}" == "--sunrise-master" || "${1:-}" == "--staircase-master" || "${1:-}" == "--california-master" ]]; then
    # The Mac capture writes HEVC and 800 stereo samples per frame.
    # Copy the picture without decoding or scaling it.
    folder="${2:?Supply the film directory}"
    master="$folder/California-Dreamin.mp4"
    stem=Coast
    if [[ $1 == --sierra-master ]]; then
        master="$folder/High-Sierra.mp4"
        stem=Sierra
    elif [[ $1 == --passage-master ]]; then
        master="$folder/Pacific-Passage.mp4"
        stem=Passage
    elif [[ $1 == --mesa-master ]]; then
        master="$folder/Canyon-Country.mp4"
        stem=Mesa
    elif [[ $1 == --rim-master ]]; then
        master="$folder/Rim-Sunrise.mp4"
        stem=Rim
    elif [[ $1 == --sunrise-master ]]; then
        master="$folder/Slickrock-Sunrise.mp4"
        stem=Sunrise
    elif [[ $1 == --staircase-master ]]; then
        master="$folder/Grand-Staircase.mp4"
        stem=Staircase
    fi
    "${FFMPEG:-ffmpeg}" -v error -y -i "$master" -i "$folder/$stem.wav" \
      -map 0:v:0 -map 1:a:0 -c:v copy -tag:v hvc1 -c:a aac -b:a 320k \
      -movflags +faststart "$folder/$stem-mixed.mp4"
    mv "$folder/$stem-mixed.mp4" "$master"
    exit
fi
compress() {
    local input="$1" output="$2" rate="$3"
    shift 3
    "${FFMPEG:-ffmpeg}" -v error -y "$@" -i "$input" -an -c:v libx264 -crf 17 -threads 6 -preset medium \
      -pix_fmt yuv420p -maxrate "$rate" -bufsize "$rate" -movflags +faststart -g 60 \
      -colorspace bt709 -color_trc bt709 -color_primaries bt709 ".work/$output.mp4"
    mv ".work/$output.mp4" "movies/$output.mp4"
}
if [[ "${1:-}" == "--course-only" || "${1:-}" == "--sierra-only" || "${1:-}" == "--passage-only" || "${1:-}" == "--mesa-only" || "${1:-}" == "--rim-only" || "${1:-}" == "--sunrise-only" || "${1:-}" == "--staircase-only" || "${1:-}" == "--california-only" || "${1:-}" == "--canyon-only" || "${1:-}" == "--grandview-only" ]]; then
    # Allocate a single budget over the whole drive. The moving pines and
    # broken lava need more bits than the hold above the rim. Keep both
    # passes at 4K60 and compare every frame to the original HEVC capture.
    input="${2:-.work/studio/Grand-Canyon-Country.mp4}"
    stem=canyon
    name=grand-canyon-country
    frames=720
    rate=65.5M
    gop=60
    tuning='aq-mode=2:aq-strength=0.9:qcomp=0.46:deblock=-1,-1'
    audio=(-an)
    if [[ $1 == --course-only ]]; then
        # Each cut contains 180 consecutive ticks from Watch with one
        # stereo block per tick. The atlas reads the same station report.
        folder="${2:?Supply the course film directory}"
        course="${3:?Supply the film name}"
        case "$course" in
          ROMO|WHSA|YELL|ACAD|MORA|LAVO) name=$(echo "$course" | tr 'A-Z' 'a-z'); frames=360; rate=86M ;;
          Mojave)
            name=mojave-madness; rate=65M
            # Detailed rocks and silhouettes at Hidden Valley need more
            # bits than the open sand and pavement in the final two cuts.
            tuning="aq-mode=2:aq-strength=0.56:qcomp=0.72:deblock=-1,-1:psy-rd=0.32:rc-lookahead=90:zones=0,179,b=1.24/180,359,b=1.07/360,539,b=1.045/540,719,b=0.89"
            ;;
          *) echo "Unknown course film" >&2; exit 1 ;;
        esac
        # Protect the moving foliage at Nisqually Vista and Great Head.
        if [[ $course == MORA ]]; then
            rate=99M
            tuning="aq-mode=2:aq-strength=0.8:qcomp=0.67:deblock=-1,-1:zones=56,179,b=1.18/180,359,b=0.91"
        fi
        if [[ $course == ACAD ]]; then
            rate=114M
            tuning="aq-mode=2:aq-strength=0.64:qcomp=0.70:deblock=-1,-1:psy-rd=0.38:rc-lookahead=90"
        fi
        if [[ $course == ROMO || $course == YELL ]]; then
            # A forest crossing and the bright grass around Mud Volcano
            # both put fine texture across the entire width of the image.
            rate=104M
            [[ $course == YELL ]] && rate=115M
            tuning="aq-mode=2:aq-strength=0.62:qcomp=0.70:deblock=-1,-1:psy-rd=0.40:rc-lookahead=90"
        fi
        stem="course-$name"
        input="$folder/$course-mixed.mp4"
        "${FFMPEG:-ffmpeg}" -v error -y -i "$folder/$course.mp4" -i "$folder/$course.wav" \
          -map 0:v:0 -map 1:a:0 -c:v copy -tag:v hvc1 -c:a aac -b:a 320k -movflags +faststart "$input"
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --sierra-only ]]; then
        input="${2:-.work/studio/High-Sierra.mp4}"
        stem=sierra
        name=high-sierra
        rate=63.0M
        # Four 180-frame shots. Keep more detail in the moving meadow
        # grass at Cook’s Meadow and at the cut out of Tioga Pass.
        tuning="$tuning:zones=0,179,b=0.83/180,359,b=0.93/360,489,b=1.205/490,519,b=1.32/520,539,b=1.88/690,705,b=1.08/706,719,b=1.52"
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --passage-only ]]; then
        input="${2:-.work/studio/Pacific-Passage.mp4}"
        stem=passage
        name=pacific-passage
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --mesa-only ]]; then
        input="${2:-.work/studio/Canyon-Country.mp4}"
        stem=mesa
        name=canyon-country
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --rim-only ]]; then
        input="${2:-.work/studio/Rim-Sunrise.mp4}"
        stem=rim
        name=rim-sunrise
        frames=960
        rate=47M
        gop=120
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --sunrise-only ]]; then
        input="${2:-.work/studio/Slickrock-Sunrise.mp4}"
        stem=sunrise
        name=slickrock-sunrise
        frames=960
        rate=47M
        gop=120
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --staircase-only ]]; then
        input="${2:-.work/studio/Grand-Staircase.mp4}"
        stem=staircase
        name=grand-staircase
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --california-only ]]; then
        input="${2:-.work/studio/California-Dreamin.mp4}"
        stem=california
        name=california-dreamin
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    elif [[ $1 == --grandview-only ]]; then
        input="${2:-.work/studio/Grandview-score.mp4}"
        stem=grandview
        name=grandview
        # The uninterrupted take follows distance, so its duration comes
        # from the exact number of 60 Hz samples in the Watch pass.
        frames=$(node -e 'console.log(JSON.parse(require("fs").readFileSync(process.argv[1])).length)' "$(dirname "$input")/Grandview.json")
        (( frames > 600 && frames <= 3600 ))
        # Give the long hold above the canyon its own quality allowance.
        # A two-pass encoder otherwise spends it on the moving forest.
        rate=$(( 97900000 * 8 * 60 / frames ))
        gop=120
        # The dense stretches of sunlit juniper pick up small block
        # edges in the browser copy. Spend a little more there and
        # reserve detail for the nearly static view above the flags.
        # Cut by remaining distance so a different Watch speed moves
        # these windows with the road. Values are relative bit weights.
        zones=$(node - "$(dirname "$input")/Grandview.json" <<'NODE'
const metres=JSON.parse(require('node:fs').readFileSync(process.argv[2]));
const at=distance=>metres.findIndex(m=>m<=distance);
const forest=[
  [0,at(610.25),0.854],[at(610.25),at(564.5),0.924],
  [at(525.5),at(450.5),1.071],[at(450.5),at(401.5),1.148],
  [at(401.5),at(311.5),1.048],[at(311.5),at(227.5),1.153],
  [at(227.5),at(135),1.054],[at(73.5),at(2),0.942],
  [at(0),metres.length-56,1.364],[metres.length-56,metres.length,1.82]
];
console.log(forest.map(([a,b,weight])=>{
  if(a<0||b<=a)throw Error('Incomplete Grandview drive');
  return a+','+(b-1)+',b='+weight;
}).join('/'));
NODE
)
        tuning="aq-mode=2:aq-strength=0.77:qcomp=0.694:deblock=-1,-1:psy-rd=0.49:rc-lookahead=96:zones=$zones"
        audio=(-map 0:v:0 -map 0:a:0 -c:a copy)
    fi
    mkdir -p .work
    passlog="$(mktemp -d ".work/$stem-encode.XXXXXX")"
    trap 'rm -f "$passlog"/stage-0.log "$passlog"/stage-0.log.mbtree "$passlog"/output.mp4; rmdir "$passlog"' EXIT
    film="$passlog/output.mp4"
    for pass in 1 2; do
        if [[ $pass == 1 ]]; then output=(-f null -); else output=(-movflags +faststart "$film"); fi
        "${FFMPEG:-ffmpeg}" -v error -y -threads 3 -i "$input" "${audio[@]}" -c:v libx264 -threads 6 \
          -preset slow -pix_fmt yuv420p -b:v "$rate" -g "$gop" -tune film \
          -x264-params "$tuning" \
          -colorspace bt709 -color_trc bt709 -color_primaries bt709 \
          -pass "$pass" -passlogfile "$passlog/stage" "${output[@]}"
    done
    if (( $(wc -c <"$film") >= 100000000 )); then echo "$name movie exceeds 100 MB" >&2; exit 1; fi
    "${FFMPEG:-ffmpeg}" -hide_banner -v error -threads 2 -i "$film" -threads 3 -i "$input" \
      -filter_complex_threads 3 -filter_complex \
      "[0:v]split[c][d];[1:v]split[a][b];[c][a]psnr=stats_file=.work/$stem.psnr[p];[d][b]ssim=stats_file=.work/$stem.ssim[s]" \
      -map '[p]' -map '[s]' -an -f null -
    check_frames() {
        awk -v key="$1" -v minimum="$2" -v expected="$frames" '
            BEGIN {m=1e6}
            {for(i=1;i<=NF;i++) if(split($i,f,":")==2 && f[1]==key){count++; if(f[2]+0<m)m=f[2]+0}}
            END {print count,"frames, lowest",key,m; exit (count!=expected || m<minimum)}' "$3"
    }
    check_frames psnr_y 38 ".work/$stem.psnr"
    check_frames All .96 ".work/$stem.ssim"
    if [[ $1 == --course-only || $name == high-sierra || $name == pacific-passage || $name == canyon-country || $name == rim-sunrise || $name == grandview || $name == slickrock-sunrise || $name == grand-staircase || $name == california-dreamin ]]; then
        # A video re-encode must preserve the original AAC samples.
        mix_hash() {
            "${FFMPEG:-ffmpeg}" -v error -i "$1" -map 0:a:0 -c:a copy -f hash -hash sha256 -
        }
        before=$(mix_hash "$input")
        after=$(mix_hash "$film")
        [[ $before == SHA256=* && $before == "$after" ]] || { echo "$name audio changed" >&2; exit 1; }
    fi
    mv "$film" "movies/$name.mp4"
    exit
fi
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
