"""Make the two Blue Ridge water loops with the game's existing foley tools."""
from tempfile import TemporaryDirectory
import wave
from pathlib import Path
import subprocess
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'geography/explore'))
from breeze import band, mod, place, RATE, rise, stereo, ticks, uniform


def water(name, field):
    # Keep capacity for the engine, weather, footsteps and UI. Encode a
    # whole number of AAC frames with no silent lead-in in the source.
    field -= field.mean(axis=0)
    field = .49*np.tanh(field*(.09/(.49*field.std())))
    raw = np.rint(field*32767).astype('<i2')
    dest = ROOT/'apple/Audio'/(name+'.m4a')
    with TemporaryDirectory() as temp:
        wav, aac = Path(temp)/'bed.wav', Path(temp)/'bed.m4a'
        with wave.open(str(wav),'wb') as f:
            f.setparams((2,2,RATE,len(field),'NONE','not compressed'))
            f.writeframes(raw.tobytes())
        subprocess.run(['/usr/bin/afconvert','-f','m4af','-d','aac ','-b','144000',
                        '-q','127',str(wav),str(aac)],check=True)
        dest.write_bytes(aac.read_bytes())
    print(name, len(field)/RATE, 'seconds', round(20*np.log10(field.std()),1), 'dB RMS')


def flow():
    n = 20*RATE
    # Lower plunge, surface churn and high mist move independently.
    body = mod(n,[2,3,7,9,12])[:,None]
    spray = mod(n,[4,11,13,17,27,51])[:,None]
    x = stereo(n,63,286,.54,.32)*(.63+.07*body)
    x += stereo(n,250,2120,.43)*(.57+.04*body+.046*spray)
    x += stereo(n,1550,8400,.36,.89)*(.18+.032*spray)
    t = ticks(.13)
    for _ in range(530):
        splash = band(len(t),840,7600,.58)*rise(t,.0015,uniform(.009,.032))
        place(x,splash*uniform(.09,.49),uniform(0,n/RATE),uniform(-1,1))
    water('ridge_flow',x)


def shore():
    n = 28*RATE
    # Small irregular wavelets breaking on a shallow bank.
    x = stereo(n,110,860,.69)*(.106+.027*mod(n,[2,5,9,17])[:,None])
    for _ in range(55):
        at = uniform(0,n/RATE)
        pan = uniform(-.94,.94)
        t = ticks(1.45)
        advance = band(len(t),110,820,.61)*rise(t,.054,uniform(.12,.25))
        retreat = band(len(t),230,3150,.41)*rise(t,.12,.18)
        level = uniform(.21,1.1)
        place(x,advance*level,at,pan)
        place(x,retreat*level*.48,at+.096,pan*.74)
        for _ in range(12):
            b = ticks(.094)
            pop = band(len(b),770,6400,.52)*rise(b,.0008,uniform(.005,.021))
            place(x,pop*level*uniform(.11,.65),at+uniform(.03,.39),pan)
    water('ridge_shore',x)


if __name__=='__main__':
    flow()
    shore()
