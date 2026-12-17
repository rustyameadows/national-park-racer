"""Rebuild the three short Lost & Found cues with Python and NumPy.

All sounds are synthesized. The radio conveys an incoming call in two tones.
The text of the dispatch is always available in the game's journal.
"""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "explore"
RATE = 24000
TAU = 2 * np.pi
rng = np.random.default_rng(6604)


def cue(seconds):
    return np.zeros(round(RATE * seconds))


def play(bus, start, sound):
    j = round(start * RATE)
    bus[j:j + len(sound)] += sound[:len(bus) - j]


def key(bus, start, duration):
    # Press-to-talk click and a brief, rounded band of static.
    buf = cue(duration)
    t = np.arange(len(buf)) / RATE
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    noise = np.fft.rfft(rng.normal(size=len(buf)))
    noise *= np.exp(-((f - 2160) / 1030)**2)
    hiss = np.fft.irfft(noise, n=len(t))
    play(bus, start, (.25*hiss + .64*np.cos(TAU*503*t)*np.exp(-269*t)) *
         (1-np.exp(-t*830))*np.exp(-t*2.7/duration)*np.minimum(1, (duration-t)*190))


def bell(bus, start, midi, strength, decay, radio=False):
    t = np.arange(round(RATE * decay * 6.5)) / RATE
    freq = 440 * 2**((midi - 69) / 12)
    phase = TAU * freq * t
    wavelet = np.sin(phase + .33 * np.exp(-32*t))
    wavelet += .18 * np.sin(phase*2.005) * np.exp(-8*t)
    if radio:
        wavelet = np.tanh(1.23*wavelet)
        tail = np.minimum(1, (t[-1]-t)*173)
    else:
        wavelet += .23 * np.sin(phase*3.93) * np.exp(-19*t)
        tail = np.exp(-t/decay)
    play(bus, start, strength * wavelet * tail * (1-np.exp(-533*t)))


def save(name, buf):
    buf[-600:] *= np.linspace(1, 0, 600)
    with wave.open(str(OUT / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", ""))
        out.writeframes((np.tanh(buf) * 29900).astype("<i2").tobytes())


call = cue(.46)
key(call, .006, .113)
bell(call, .078, 76, .32, .012, True)
bell(call, .186, 81, .27, .019, True)
key(call, .311, .146)
save("dispatch", call)

find = cue(.53)
bell(find, .002, 74, .63, .068)
bell(find, .078, 81, .61, .082)
bell(find, .119, 86, .23, .09)
save("stow", find)

thanks = cue(1.66)
key(thanks, .002, .119)
for offset, note in enumerate([62, 69, 74, 78, 81]):
    bell(thanks, .054 + offset*.096, note, .52-.04*offset, .143)
bell(thanks, .619, 86, .48, .19)
bell(thanks, .625, 78, .34, .163)
bell(thanks, .609, 62, .51, .205)
save("patch", thanks)
