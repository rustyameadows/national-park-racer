# Grandview · music for the South Rim finish

[The trip brief](../../../docs/Parkbound-Road-Trips-and-Destinations.md) calls for a build in the last trees. The two loops open quietly on picked strings. Bass, drums and brushed accents join near the point and thin out before the flag. The final chord can ring as the camera lifts. Explore keeps the wind and tree sounds.

[The score](score.py) synthesizes every instrument, pick transient and reflection using a deterministic seed. Both stereo layers last twelve bars at 120 BPM, or 1,152,000 samples per channel at 48 kHz. The four-second closing chord is independent of bar position. [GrandviewMusic](../../Platform/GrandviewMusic.swift) starts the two players on the same audio clock. It follows the distance of the nearer player. Holding still leaves the music running. Pausing and resuming re-align the playheads. The chord plays once per race.

| Distance remaining | What happens |
|---|---|
| 695 to 535 m | The strings fade in. |
| 515 to 240 m | Percussion and bass build. |
| 124 to 45 m | The rhythm drops away. |
| 59 to 3 m | The string loop fades. |
| 32 m | The resolving chord enters. |
| Both players finished, or solo finished | The shared wind fades over the rim shot. |

## Reproduce

Use Python 3.14, NumPy 2.5.5 and SciPy 1.18.1 from the [terrain environment](../../../web/gpu/parks/grand_canyon/requirements.txt). Export `FFMPEG` with the path to FFmpeg 7.1 if needed. From the root, run the following to listen and check the tracks before updating the game.

```sh
work="$(mktemp -d)"
python -B apple/Tools/grandview/score.py "$work/stems"
apple/Tests/GrandviewMusic.sh "$work/stems" "$work/preview.wav"
apple/Tests/GrandviewMusic.sh "$PWD/apple/Audio"
```

[The test](../../Tests/GrandviewMusicTests.swift) decodes the same AAC files with AVFAudio, then tests the mix at three frame rates, three speeds, both seat orders, reversal and a fresh race. Supplying the optional second argument renders a 27-second listening example at 30 m/s using the game's gain curves. It omits motor, weather and effects. Listen to the first entrance, the decay after the drums stop and the transition into open wind in the game. Keep the release stems in `apple/Audio`. After a reviewed change, render the [Game Guide example](../../../game-guide/music/grandview.m4a) from the installed files.

```sh
apple/Tests/GrandviewMusic.sh "$PWD/apple/Audio" "$work/installed.wav"
"${FFMPEG:-ffmpeg}" -v error -y -i "$work/installed.wav" -codec:a aac -b:a 224k -movflags +faststart game-guide/music/grandview.m4a
```
