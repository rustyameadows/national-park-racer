"""Mix the trailer's original score with Parkbound's own kart and patch sounds."""
import argparse
from pathlib import Path
import wave
import numpy as np
from scipy.signal import resample_poly, butter, sosfilt

root = Path(__file__).resolve().parents[3]
rate = 48000
count = 40 * rate


def read(path):
    with wave.open(str(path), "rb") as file:
        assert file.getsampwidth() == 2
        data = np.frombuffer(file.readframes(file.getnframes()), "<i2")
        data = data.reshape(-1, file.getnchannels()) / 32768
        if data.shape[1] == 1:
            data = np.repeat(data, 2, axis=1)
        if file.getframerate() != rate:
            data = resample_poly(data, rate, file.getframerate(), axis=0)
        return data


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("score", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--repo", type=Path, default=root)
    args = p.parse_args()
    music = read(args.score)
    assert music.shape == (count, 2)
    fx = np.zeros_like(music)

    def cue(name, start, peak, pitch=1.0, duration=None, end_pitch=None, pan=0.0):
        path = args.repo / ("explore" if name in ("patch", "stow") else "sounds")
        sound = read(path / (name + ".wav"))
        n = min(count-round(start*rate), round(duration*rate) if duration else int(len(sound)/abs(pitch)))
        if pitch < 0:
            sound = sound[::-1]
        phase = np.cumsum(np.linspace(abs(pitch), abs(end_pitch or pitch), n)) % len(sound)
        x = np.arange(len(sound))
        layer = np.column_stack([np.interp(phase, x, channel) for channel in sound.T])
        sample = np.arange(n)
        fade = np.minimum(1.0, np.minimum(sample/300, (n-1-sample)/(0.1*rate)))
        layer *= fade[:, None] * np.sqrt([1-pan, 1+pan])
        i = round(start*rate)
        fx[i:i+n] += layer * (10**(peak/20) / max(0.001, abs(layer).max()))

    # The approach, release, midair gesture, landing and bank.
    cue("rush", 0, -21, 0.64, 3.94, 1.02)
    cue("engine", 4, -22, 0.77, 2.25, 1.53)
    cue("sand", 4, -26, 0.63, 2.2, 1.20)
    cue("charge1", 5.20, -22)
    cue("charge2", 5.67, -21)
    cue("hop", 6.2, -14.5, 0.89)
    cue("rush", 6.28, -25, 0.79, 2.1, 1.1)
    cue("pickup", 6.70, -20, 1.35)
    cue("land", 8.50, -14.5)
    cue("patch", 8.56, -17)
    cue("clean_pass", 9.60, -16.5)
    # Belle Barrel and the two-jump West Entrance line.
    cue("engine", 12, -22, 0.8, 1.3, 1.26)
    cue("charge2", 12.55, -22)
    cue("hop", 13.16, -15)
    cue("rush", 13.65, -18, 1.1, 1.47, 1.63, -0.28)
    cue("land", 16.03, -14)
    cue("patch", 16.07, -18, 1.08)
    cue("boost", 17.0, -16)
    cue("engine", 17.0, -23, 0.95, 1.16, 1.95)
    cue("hop", 18.08, -15, 0.84)
    cue("rush", 18.6, -18.5, 1.63, 1.55, 0.81, 0.29)
    cue("land", 20.59, -14)
    cue("patch", 20.65, -19.5, 1.21)
    cue("engine", 20.69, -24, 1.08, 3.3, 1.71)
    cue("boost", 21.12, -20, 1.12)
    cue("hop", 22.02, -17, 1.29)
    cue("land", 22.76, -16)
    cue("clean_pass", 23.035, -15)
    # Replay, marked retry, passport and end card.
    cue("rush", 24, -20, -1.56, 1.15, -0.59)
    cue("hop", 24.58, -22, -1.01)
    cue("tick", 25.2, -23)
    cue("rush", 26.06, -31, 0.48, 3.79, 0.99)
    cue("boost", 30, -16, 1.16)
    cue("hop", 30.59, -16)
    cue("rush", 31.10, -18, 1.4, 1.56, 0.70, -0.19)
    cue("land", 33.03, -13.5)
    cue("stow", 34, -18)
    cue("tick", 36, -18.5, 1.26)
    cue("patch", 36.05, -21, 1.0)
    cue("hop", 38, -19, 0.76)
    cue("rush", 38.38, -28, 0.95, 1.4)
    mix = music + sosfilt(butter(2, 48, "high", fs=rate, output="sos"), fx, axis=0)
    mix *= min(1, 0.83/np.max(abs(mix)))
    with wave.open(str(args.output), "wb") as file:
        file.setparams((2, 2, rate, count, "NONE", "PCM"))
        file.writeframes(np.rint(32767*mix).astype("<i2").tobytes())
    print("Duration", len(mix)/rate, "s, peak", round(20*np.log10(abs(mix).max()), 2), "dBFS")


if __name__ == "__main__":
    main()
