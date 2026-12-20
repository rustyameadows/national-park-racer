# Freestyle trailer

Run the following from the repository root after a [Mac Release build](../../README.md#build-and-run). Use a Python 3.12 environment with NumPy 2.3.5 and SciPy 1.15.3. The authoring tools are separate from the offline game.

```sh
out="$(mktemp -d /tmp/parkbound-cut-XXXXXXXX)"
game=apple/.build/DerivedData/Build/Products/Release/Parkbound.app/Contents/MacOS/Parkbound
tools=apple/Tools/freestyle
"$game" --freestyle-trailer "$out"
python3 "$tools/score.py" "$out/score.wav"
python3 "$tools/mix.py" "$out/score.wav" "$out/mix.wav"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swiftc -parse-as-library -swift-version 6 "$tools/finish.swift" -o "$out/finish"
"$out/finish" "$out/Freestyle-picture.mp4" "$out/mix.wav" "$out/Freestyle.mp4"
echo "$out"
```

The [capture script](../../Parkbound/FreestyleTrailer.swift) drives Maple from the actual Skull Rock, Belle and West Entrance starts with an empty temporary profile. Steering, jump, boost, replay and bank go through the game. The final passport comes from those runs. The cut uses game-time slow motion, staged camera moves, the real Freestyle and replay overlays, and editorial titles and control hints. The soundtrack is original to this trailer, with kart and reward sounds from the game. Its 60 fps timeline is independent of live performance.

Add `--proof` to the capture command for stills and the event list only. Inspect the hero’s face, granite landing, earned patch, best-score card, replay orbit, retry and passport. If the move timing changes, check `events.txt` and update the sound cues in `mix.py`. Keep the replaceable movies, audio renders and review stills outside the source tree.

## Loose Gravel

An original Parkbound Freestyle instrumental. All sounds come from seeded synthesis, including the picked strings, organ, drum kit, room response, reversed guitar and tape slowdown.

The score is a stereo WAV. It runs for exactly 1,920,000 sample frames at 48 kHz, with signed 16-bit PCM. It is 20 bars of 4/4 at 120 BPM. One beat is 0.5 s and one bar is 2 s.

| In | Cue |
| --- | --- |
| 0 s | A mixolydian guitar hook and backbeat |
| 8 s | Low-octave guitar answers and organ |
| 16 s | F♯ minor lift and twin guitar harmony |
| 23.53 s | Tape slowdown |
| 24 s | Half-time kit with the opening guitar played in reverse |
| 28 s | Snare and tom build |
| 30 s | Full-band return |
| 38 s | Final A6 chord and cymbal wash |
| 40 s | Silence |
