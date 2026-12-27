#!/usr/bin/env python3
"""Grandview · original Parkbound cue. Render both stems and the resolving chord.

12 bars, 4/4 at 120 BPM, 48 kHz. As for the Freestyle trailer, synthesize every
string, drum head, shaker, pick transient and room response from a fixed seed.
The two loops share one clock. Stop the drums without cutting off the strings.
"""
from pathlib import Path
import argparse
import os
import subprocess

import numpy as np
from scipy import signal

RATE=48000
BAR=RATE*2
SPAN=12*BAR
rng=np.random.default_rng(20261227)
TAU=np.pi*2

def band(samples,lo=48,hi=14600):
    return signal.sosfilt(signal.butter(2,[lo,hi],'bandpass',fs=RATE,output='sos'),samples,axis=0)

def texture(t,lo,hi):
    n=band(rng.normal(size=len(t)),lo,hi)
    return n/(np.std(n)+1e-9)

def clock(seconds):
    return np.arange(round(seconds*RATE))/RATE

def pluck(note,duration,bass=False,harmonic=False,slide=0):
    """Dispersive string with a moving pick, a shorter high end and a wooden body."""
    t=clock(duration)
    hz=440*2**((note-69+rng.uniform(-.027,.027))/12)
    pitch=hz*(1+.005*np.exp(-t/.02)+.0011*np.sin(TAU*t*4.9))
    if slide:pitch*=2**((slide/12)*np.exp(-t/.057))
    phase=np.cumsum(pitch)*(TAU/RATE)
    pick=rng.uniform(.184,.267)
    y=np.zeros_like(t)
    for i in range(1,min(24,int(14900/hz))):
        resonance=.92+.33*np.cos(hz*i/88)
        a=resonance*np.sin((.345 if harmonic else pick)*np.pi*i)/i**(1.55 if bass else 1.18)
        decay=np.exp(-t*(.92+.35*i+i*i*.019)*(.72 if harmonic else 1.))
        y+=a*decay*np.sin(i*phase*(1+.000042*i*i)+.072*i)
    y+=texture(t,712,6511)*np.exp(-t*137)*(.057 if bass else .153)
    y+=np.sin(t*TAU*(106 if bass else 211))*np.exp(-t*27)*.075
    return y*np.minimum(1.,t/.003)*np.minimum(1.,(t[-1]-t)/min(.28,duration*.37))**2

def skin(hz,duration,fall,rough=0.):
    t=clock(duration)
    p=TAU*hz*(t+.009*(1-np.exp(-t*72)))
    tone=(np.sin(p)+.37*np.sin(1.53*p)+.15*np.sin(p*2.11))*np.exp(-t*fall)
    sand=texture(t,1220,8590)*np.exp(-t*28)*rough
    return (tone+sand)*np.minimum(1.,t/.0023)*np.minimum(1.,(t[-1]-t)/.04)

def brush(length,edge):
    t=clock(length)
    return texture(t,edge,11300)*(1.-np.exp(-t*390))*np.exp(-t*(5./length))

def hit(bus,beat,y,level,pan=0,human=.006):
    first=round(RATE*(beat*.5+rng.uniform(-human,human)))%len(bus)
    x=level*np.outer(y,np.sqrt([.5-.5*pan,.5+.5*pan]))
    n=min(len(y),len(bus)-first)
    bus[first:first+n]+=x[:n]
    if n<len(y):bus[:len(y)-n]+=x[n:]

def space(samples,length=.86):
    """Circular early reflections, with different walls at left and right."""
    t=clock(length)
    output=samples.copy()
    for ch in range(2):
        ir=texture(t,220,7310)*np.exp(-t*5.5/length)*np.minimum(1.,t*37)
        ir*=.207/np.linalg.norm(ir)
        for sec,w in [(.031,.123),(.063,.137),(.125,.105),(.375,.156)]:
            ir[int(RATE*sec*(1.+(.08 if ch else -.08)))]+=w
        room=np.fft.rfft(ir,n=len(samples))
        output[:,ch]+=np.fft.irfft(np.fft.rfft(samples[:,ch]*.81+.19*samples[:,1-ch])*room)
    return output

def cue():
    pine=np.zeros((SPAN,2))
    pulse=pine.copy()
    point=np.zeros((4*RATE,2))
    # Open D and A carry through each change. Close the last bar across
    # the seam so a player who stops under the pines can take their time.
    changes=[
        (38,50,57,64,66),(42,49,57,62,69),(43,50,59,62,69),(43,47,57,62,66),
        (38,54,57,62,69),(37,52,57,62,64),(35,50,57,62,66),(40,52,55,59,64),
        (43,50,57,59,66),(42,50,57,62,69),(40,50,55,62,71),(33,52,57,62,64)]
    for bar,chord in enumerate(changes):
        anchor=4*bar
        for step,i,vol in [(0,1,.32),(.75,2,.255),(1.48,4,.23),(2,3,.263),(2.75,2,.238),(3.53,3,.22)]:
            if step==2 and bar%3==2:continue
            hit(pine,anchor+step,pluck(chord[i],1.04 if step==0 else .697),vol,.38 if i%2 else -.52)
        for j,n in enumerate(chord[1:]):
            hit(pine,anchor+1.94+.026*j,pluck(n,1.24),.113,.56)
        for step,n,length,v in [(0,chord[0],.72,.43),(1.75,chord[0]+12,.21,.17),(2.50,chord[0]+7,.51,.32)]:
            hit(pulse,anchor+step,pluck(n,length,bass=True),v,-.06)
        for step,amp in [(0,.32),(1.5,.21),(2.50,.26)]:
            hit(pulse,anchor+step,skin(64,.39,12.4,.091),amp,human=.003)
        for step in [1.02,3.02]:
            hit(pulse,anchor+step,skin(183,.28,19,.57),.17,-.17)
            hit(pulse,anchor+step+.013,brush(.162,942),.131,.28)
        for j in range(8):
            hit(pulse,anchor+j*.5+.013,brush(.077 if j%2==0 else .12,3810),.049 if j%2==0 else .105,.38)
        if bar in (2,6,9,11):
            hit(pulse,anchor+3.55,skin(130,.32,13,.27),.158,.53)
    # High answers use the space between bass notes.
    for at,n,d,glide in [(2.43,69,1.1,-2),(4,74,1.63,0),(7.46,71,.79,0),(8.95,69,.71,0),
                         (10.5,66,1.28,0),(16.5,64,.58,0),(17.43,66,.57,-1),(18.42,69,2,0),
                         (23.52,64,.62,0),(25.5,62,1.42,0),(29.45,67,1.2,0),(31.43,71,.56,-2),
                         (32.46,69,1.35,0),(35,74,.83,0),(37.47,76,1.4,-2),(40,71,1.19,0),
                         (43,69,.77,0),(44.5,64,2.12,0)]:
        hit(pine,at,pluck(n,d,harmonic=True,slide=glide),.313,-.125)
    for i,note in enumerate([38,50,57,64,66,74,81]):
        hit(point,.104*i,pluck(note,2.96,bass=i==0,harmonic=i>2),.33-i*.018,(i-3)*.204,human=0)
    hit(point,.02,brush(.74,2470),.099,.12,human=0)
    result={}
    for key,bus,room in [('pines',pine,1.36),('pulse',pulse,.55),('point',point,1.7)]:
        x=space(bus,room)
        x=band(np.concatenate([x[-RATE:],x]),36,15200)[RATE:]
        x=np.tanh(1.85*x)
        x*=.108/np.sqrt(np.mean(x[:min(SPAN,RATE*2)]**2))
        x*=min(1.,.845/np.max(np.abs(x)))
        if key=='point':
            fade=np.minimum(1.,clock(4)/.016)
            x*=(fade*fade[::-1])[:,None]
        result[key]=x
    return result

def encode(path,x):
    print(path.name,len(x),'samples, RMS',round(float(np.sqrt(np.mean(x*x))),4))
    subprocess.run([os.environ.get('FFMPEG','ffmpeg'),'-loglevel','error','-y','-f','f32le',
                    '-ar',str(RATE),'-ac','2','-i','-','-map_metadata','-1','-c:a','aac',
                    '-b:a','224k','-movflags','+faststart',str(path)],input=x.astype('<f4').tobytes(),check=True)

if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('output',type=Path)
    out=args.parse_args().output
    out.mkdir(exist_ok=True,parents=True)
    for key,layer in cue().items():encode(out/('grandview_'+key+'.m4a'),layer)
