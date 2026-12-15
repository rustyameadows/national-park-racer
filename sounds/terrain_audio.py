"""PARKBOUND tire beds and one-shot cues. Run python3 sounds/terrain_audio.py.
Synthesized stereo 48 kHz PCM, no recordings. Requires NumPy only.
"""

from pathlib import Path
import wave
import numpy as np

RATE = 48000
DEST = Path(__file__).resolve().parent
PI2 = 2 * np.pi


def time_axis(duration):
    return np.arange(round(duration * RATE)) / RATE


def envelope(t, attack, tail):
    return (1.0 - np.exp(-t / attack)) * np.exp(-t / tail)


class Sound:
    def __init__(self, seconds, seed):
        self.t = time_axis(seconds)
        self.x = np.zeros((len(self.t), 2))
        self.random = np.random.default_rng(seed)
        self.uniform = self.random.uniform

    def layer(self, data, gain, pan=0., start=0.):
        pos = round(start * RATE) % len(self.t)
        # Fold the last few grains to the head of the rolling tire beds.
        end = min(len(data), len(self.t) - pos)
        angle = (pan + 1.) * .25 * np.pi
        q = data[:, None] * np.array([np.cos(angle), np.sin(angle)]) * gain
        self.x[pos:pos+end] += q[:end]
        if end < len(data):
            self.x[:len(data)-end] += q[end:]

    def brush(self, lo, hi, gain, width=.62):
        # Noise built from integer harmonics of the loop period. The phase
        # wraps exactly and stereo mid is dominant on mono speakers.
        f = np.fft.rfftfreq(len(self.t), 1. / RATE)
        filt = 1 / np.sqrt((1 + (lo / (.01 + f)) ** 8) * (1 + (f / hi) ** 8))
        for pan in [0., -width, width]:
            x = self.random.standard_normal(len(self.t))
            x = np.fft.irfft(np.fft.rfft(x) * filt, n=len(self.t))
            self.layer(x / x.std() * gain, 1. if pan == 0. else .68, pan)

    def tone(self, pos, pitch, gain, pan, tail, slope=1., overtones=(1., .31, .18)):
        t = time_axis(6. * tail)
        phase = PI2 * pitch * (t + (slope-1.) * (t-tail*(1.-np.exp(-t/tail))))
        body = sum(g * np.sin((h + 1 + h*h*.004) * phase) for h, g in enumerate(overtones))
        self.layer(body * envelope(t, .0012, tail), gain, pan, pos)

    def gravel(self, start, duration, count, gain, damp=False):
        # A brief hard contact followed by successively smaller bounces.
        for _ in range(count):
            onset = self.uniform()
            f = self.uniform(520., 3700.)
            q = self.uniform(.22, 1.) * gain * (1.0 - .68 * onset)
            pan = self.uniform(-.88, .88)
            pos = start + duration * onset**1.8
            for _ in range(2):
                t = time_axis(.042)
                x = (np.sin(PI2*f*t) + .48*np.sin(PI2*f*1.57*t)
                     + .65*self.random.standard_normal(len(t)))
                if damp:
                    x = np.convolve(x, np.hanning(32) / 15.5, mode='same')
                self.layer(x * envelope(t, .00027, self.uniform(.002, .006)), q, pan, pos)
                pos += self.uniform(.009, .032)
                q *= .31

    def water(self, start, duration, count, gain, bubbles=False):
        for _ in range(count):
            u = self.uniform()
            f = np.exp(self.uniform(np.log(185. if bubbles else 750.), np.log(1030. if bubbles else 4500.)))
            pos = start + duration * u
            q = self.uniform(.12, 1.)**2 * gain * (1. - .7*u)
            self.tone(pos, f, q, self.uniform(-.92, .92), self.uniform(.005, .018), 1.65, (1., .11))

    def write(self, name, rms, peak, loop=False):
        if not loop:
            self.x *= np.minimum(1., self.t[:, None] / .001)
            self.x *= np.minimum(1., self.t[::-1, None] / .038)
        # Gently limit transients without normalizing every quiet detail.
        x = self.x * (10**(rms/20.) / self.x.std())
        limit = 10**(peak/20.)
        x = limit * np.tanh(x / limit)
        pcm = np.rint(x * 32767).astype('<i2')
        with wave.open(str(DEST / (name + '.wav')), 'wb') as w:
            w.setparams((2, 2, RATE, len(pcm), 'NONE', 'not compressed'))
            w.writeframes(pcm.tobytes())
        print(f'{name:12} RMS {20*np.log10(x.std()):6.2f}  peak {20*np.log10(np.max(abs(x))):6.2f}')


def tire_beds():
    snow = Sound(2.68, 821)
    t = snow.t
    cycle = PI2 * t / snow.t.size * RATE
    snow.brush(80, 530, .68 + .19*np.sin(17*cycle) + .12*np.sin(9*cycle))
    snow.brush(620, 1580, .45 + .07*np.sin(7*cycle))
    snow.brush(2200, 5600, .18)
    # Short, slightly asynchronous squeaks of packed snow under the axles.
    for _ in range(74):
        snow.tone(snow.uniform(0., 2.68), snow.uniform(270., 710.), snow.uniform(.26,.7),
                  snow.uniform(-.8,.8), .025, .86, (1., .58, .17))
    for start in np.arange(8) * .335:
        snow.gravel(start, .335, 86, 1.6, True)
    snow.write('snow_run', -11.6, -2.6, True)

    wash = Sound(3.14, 320)
    cycle = PI2 * wash.t / wash.t.size * RATE
    wash.brush(88, 590, .48 + .08*np.sin(17*cycle))
    wash.brush(780, 2160, .49 + .05*np.sin(37*cycle))
    wash.brush(3050, 8800, .56 + .11*np.sin(9*cycle))
    for start in np.arange(10) * .314:
        wash.water(start, .314, 112, .59)
    wash.write('wash_run', -11.8, -2.8, True)


def water_cues():
    ford = Sound(.51, 854)
    t = ford.t
    for start in [.0, .055]:
        x = np.maximum(.0, t-start)
        ford.brush(870, 8200, .56*envelope(x, .012, .084))
        ford.brush(120, 850, .8*envelope(x, .007, .053))
        ford.water(start, .29, 63, .59)
    ford.write('ford', -28.6, -12.5)

    splash = Sound(1.19, 117)
    t = splash.t
    splash.tone(.025, 136, 1.25, 0., .113, .40)
    splash.brush(46, 310, 1.22*envelope(t, .017, .17))
    splash.brush(360, 2050, .87*envelope(t, .022, .136))
    splash.brush(1960, 8700, .72*envelope(t, .046, .17))
    splash.water(.046, .73, 225, .88)
    splash.water(.173, .85, 86, .97, True)
    splash.write('splash', -25.4, -9.4)


def banks():
    snow = Sound(.54, 306)
    t = snow.t
    snow.brush(57, 392, 1.2*envelope(t, .008, .082))
    snow.brush(650, 2070, .62*envelope(t, .009, .103))
    snow.brush(2650, 6200, .29*envelope(t, .043, .119))
    snow.gravel(.002, .29, 165, 1.03, True)
    snow.tone(.022, 190., .39, -.12, .050, .74)
    snow.tone(.036, 376., .25, .12, .084, 1.40)
    snow.tone(.078, 428., .21, -.18, .057, 1.16)
    snow.write('powder', -27.5, -11.)

    stones = Sound(.46, 197)
    t = stones.t
    stones.brush(147, 830, .85*envelope(t, .004, .075))
    stones.brush(1740, 5470, .33*envelope(t, .004, .113))
    stones.tone(.002, 146., 1.31, .0, .043, .89)
    stones.gravel(.0, .34, 48, .77)
    for start, pan, hz in [(.011, -.6, 1490.), (.043, .32, 860.), (.125, .48, 1940.),
                           (.182, -.61, 1240.), (.204, .45, 1055.), (.291, .35, 2367.)]:
        stones.tone(start, hz, 1.65-4.*start, pan, .017, .996, (1., .67, .08))
    stones.write('gravel', -28.3, -11.8)


def signals():
    # A passing tire rush with a short double tap of bright wood.
    clean = Sound(.455, 934)
    t = clean.t
    clean.brush(580, 4900, .31*np.exp(-((t-.088)/.05)**2))
    clean.tone(.004, 587.33, 1., -.23, .052)
    clean.tone(.063, 880., .86, .23, .064)
    clean.tone(.069, 1766., .21, .37, .046)
    clean.write('clean_pass', -31., -15.)

    # Loose grit first, then wind sliding down in pitch as the kart drops.
    drop = Sound(1.22, 135)
    t = drop.t
    drop.gravel(.0, .19, 26, .5)
    drop.brush(110, 720, .56*np.exp(-((t-.57)/.29)**2))
    drop.brush(1340, 5600, .29*np.exp(-((t-.46)/.27)**2))
    drop.layer(np.sin(PI2*(703.*t-276.*t*t)) * envelope(t, .11, .42), .65)
    drop.tone(.86, 96, 1.28, 0., .057, .65)
    drop.write('drop', -26.7, -10.7)

    # Rubber settling, a ratchet, then two notes of the D-minor score.
    back = Sound(.588, 338)
    back.tone(.0, 148., 1.36, .0, .065, .65)
    back.brush(85, 810, .57*envelope(back.t,.004,.047))
    for n in range(5):
        back.tone(.016+n*.013, 858.+67.*n, .52, .04, .008)
    back.tone(.047, 440., .82, -.16, .059)
    back.tone(.128, 587.33, 1.07, .16, .075)
    back.write('return', -28.5, -12.1)


if __name__ == '__main__':
    tire_beds()
    banks()
    water_cues()
    signals()
