"""Synthesize the offline Explore sound palette. No recordings or animal calls.

Run python3 -B geography/explore/breeze.py from the project root. Requires
NumPy and an FFmpeg executable with libvorbis on PATH. Set FFMPEG to override.
"""
import os
import subprocess
import wave
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[2]/'explore'
RATE = 32000
TAU = 2*np.pi
rng = np.random.default_rng(47119)
uniform = rng.uniform

def ticks(seconds):
    return np.arange(round(seconds*RATE))/RATE

def band(n,lo,hi,tilt=0.):
    # Circular convolution preserves continuity across a loop seam.
    freq = np.fft.rfftfreq(n,1./RATE)
    weight = 1./np.sqrt((1.+(lo/(freq+.001))**8)*(1.+(freq/hi)**8))
    weight *= (freq+lo)**(-tilt)
    weight[0] = 0.
    wave = np.fft.irfft(np.fft.rfft(rng.standard_normal(n))*weight,n)
    return wave/max(wave.std(),1.e-8)

def stereo(n,lo,hi,tilt=0.,space=.67):
    mid = band(n,lo,hi,tilt)[:,None]
    return mid + np.column_stack([band(n,lo,hi,tilt) for _ in range(2)])*space

def rise(t,attack,fall):
    return (1.-np.exp(-t/attack))*np.exp(-t/fall)

def place(dst,signal,onset,pan):
    start = int(onset*RATE)%len(dst)
    end = min(len(signal),len(dst)-start)
    a = (1+pan)*np.pi*.25
    x = signal[:,None]*[np.cos(a),np.sin(a)]
    dst[start:start+end] += x[:end]
    if end < len(x):
        dst[:len(x)-end] += x[end:]

def mod(n,rates):
    t = np.arange(n)/n
    return sum(np.sin(t*TAU*f+uniform(0.,TAU)) for f in rates)/len(rates)**.5

def write(name,x,rms,peak,loop=False):
    if not loop:
        # The two short contacts can overlap without audible joins.
        e = np.minimum(1.,ticks(len(x)/RATE)/.004)
        x *= (e*e[::-1])[:,None]
    x *= 10**(rms/20.)/x.std()
    top = 10**(peak/20.)
    x = top*np.tanh(x/top)
    raw = np.rint(x*32767).astype('<i2').tobytes()
    if loop:
        cmd = [os.getenv('FFMPEG','ffmpeg'),'-v','error','-f','s16le','-ar',
               str(RATE),'-ac','2','-i','pipe:0','-c:a','libvorbis','-q:a',
               '4','-fflags','+bitexact','-y',str(OUT/(name+'.ogg'))]
        subprocess.run(cmd,input=raw,check=True)
    else:
        with wave.open(str(OUT/(name+'.wav')),'wb') as out:
            out.setparams((2,2,RATE,len(x),'NONE','not compressed'))
            out.writeframes(raw)
    print(name,'RMS, peak (dB)',round(20*np.log10(x.std()),1),round(20*np.log10(abs(x).max()),1))

def air():
    n = 23*RATE
    breath = mod(n,[2,3,5,7,12,19])[:,None]
    shift = mod(n,[1,6,9,17])[:,None]*np.array([1.,-1.])
    out = stereo(n,61.,365.,.73,.38)*(.69+.104*breath)
    out += stereo(n,210.,1170.,.72)*(.29+.086*breath+.035*shift)
    out += stereo(n,550.,3600.,.75,.87)*(.083+.024*breath+.016*shift)
    write('open_air',out,-21.,-8.,True)

def canopy():
    n = 19*RATE
    lift = np.clip(.65+.23*mod(n,[2,3,7,16,19,31]),.1,1.1)
    out = stereo(n,207.,1720.,.51,.89)*lift[:,None]*.41
    out += stereo(n,830.,5530.,.63,1.2)*(lift[:,None]**1.5)*.22
    # Irregular shivers of leaf edges, grouped in a moving patch.
    for _ in range(78):
        start = uniform(0.,19.)
        pan = uniform(-.92,.92)
        tempo = uniform(.11,.69)
        strength = uniform(.18,.72)*lift[int(start*RATE)]
        for _ in range(rng.integers(9,43)):
            t = ticks(uniform(.032,.15))
            x = band(len(t),uniform(310.,1700.),uniform(3100.,6160.),.52)
            x *= rise(t,.003,t[-1]*.23)*strength
            place(out,x,start+tempo*uniform(),pan*.8+uniform(-.19,.19))
    write('leaf_air',out,-21.,-7.,True)

def showers():
    n = 29*RATE
    swell = np.clip(.69+.097*mod(n,[1,3,8,11,19]),.42,1.04)
    out = stereo(n,127.,1020.,.35)*.72*swell[:,None]
    out += stereo(n,850.,7410.,.79,.86)*.44*swell[:,None]
    # Distant rain merges into a bed. Nearby patter has sparse, uneven
    # attacks, each with a trace of resonance from leaf or ground contact.
    for _ in range(1680):
        t = ticks(.058)
        pos = uniform(0.,29.)
        pan = uniform(-.95,.95)
        k = uniform(390.,2600.)
        y = band(len(t),k*.6,5600.,.65)
        y += .45*np.sin(TAU*k*t*(1.+t*4.))
        wet = y*rise(t,.00041,uniform(.002,.009))
        place(out,wet*uniform(.4,3.3)*swell[int(pos*RATE)],pos,pan)
    write('soft_rain',out,-21.,-7.,True)

def step(kind,side):
    t = ticks(.36)
    n = len(t)
    out = np.zeros((n,2))
    # Shift from heel to forefoot. A dry sole rolls over grit, a wet forest
    # floor compresses, and a timber plank rings briefly at several modes.
    for onset,gain in [(.006,1.),(uniform(.084,.114),.57)]:
        core = band(n,58.,176.,.62)
        response = core*rise(t,.005,.038)
        if kind=='boards':
            for f,q in [(109.,1.15),(184.,.69),(331.,.28),(570.,.14)]:
                response += q*np.sin(TAU*t*f*uniform(.945,1.055))*rise(t,.002,.055)
            response += .56*band(n,327.,2260.)*rise(t,.0009,.014)
        else:
            hi = 4350. if kind=='sand' else 2430.
            rub = band(n,530.,hi,.36)*rise(t,.007,.036)
            response += rub*(.69 if kind=='sand' else .4)
            for _ in range(39 if kind=='sand' else 13):
                u=t[:540]
                tau=uniform(.001,.003)
                grit = band(len(u),810.,hi,.56)*rise(u,.00029,tau)
                j=int(RATE*.105*uniform()**1.7)
                response[j:j+len(u)] += uniform(.31,1.1)*grit
        place(out,response[:int(.24*RATE)]*gain,onset,side*.127)
    # Diffuse edge of each footfall. Keep the direct impact close to centre.
    out += np.roll(out[:,::-1],int(.022*RATE),axis=0)*.075
    write(kind+('_l' if side<0 else '_r'),out,-22.,-8.)

if __name__=='__main__':
    air()
    canopy()
    showers()
    for ground in ('sand','loam','boards'):
        for side in (-1,1):
            step(ground,side)
