"""Comet Run • an original Joshua Tree score for PARKBOUND.

python3 score.py
    Synthesise carved.wav (40 seamless bars at 150 BPM) and the sounds/ assets.
python3 score.py --mix telemetry.csv lap.wav
    Mix the supplied game stems and 60 Hz drive data into stereo PCM.
    CSV fields: frame,speed,drift,boost,cues. Use a space between cue names.
    Optional: skid,loose,air,hit,near_left,near_right,closing,brake
    and water,wash,damp,frost,bank_depth,out_time (positive during a tow).
    Controls are normalized except closing (signed units/s). The boost
    column may also be named surge. Missing interaction data defaults to 0.
python3 score.py --effects-only
    Rebuild the engine, road, opponent and item WAVs without the song.
python3 sounds/terrain_audio.py
    Build the wet/snow loops and terrain interaction cues.

Requires NumPy and the Python standard library. No sampled instruments.
"""

import argparse
import csv
import math
import wave
from pathlib import Path
import numpy as np

rate = 48000
length = 64
n = length * rate
out = Path(__file__).resolve().parent
rng = np.random.default_rng(42617)
pi = np.pi
sin = np.sin
tau = 2*pi
exp = np.exp
u = rng.uniform
secs = 60 / 150
stems = {}
power_cues = ['gust', 'stone', 'weed', 'aurora', 'sun', 'block', 'tag', 'wake', 'charge1', 'charge2', 'charge3']
terrain_cues = ['clean_pass','drop','splash','return','powder','gravel','ford']
cues = ['tick','go','pickup','canopy','firefly','boost','hop','land','lap','finish','bump'] + power_cues + terrain_cues
loops = ['engine','valves','road','sand','drift','rush','rival_l','rival_r','snow_run','wash_run']


def write(path, samples):
    print(f'{path.name:12s} {len(samples)/rate:7.3f} s    RMS {20*np.log10(power(samples)+1e-12):6.2f} dBFS'
          f'    peak {20*np.log10(np.max(np.abs(samples))+1e-12):6.2f} dBFS')
    dither = u(-.5,.5,samples.shape)+u(-.5,.5,samples.shape)
    pcm = np.clip(np.rint(samples*32767+dither),-32768,32767).astype('<i2')
    with wave.open(str(path),'wb') as f:
        f.setparams((2,2,rate,len(pcm),'NONE','not compressed'))
        f.writeframes(pcm.tobytes())


def read(path):
    with wave.open(str(path),'rb') as f:
        if (f.getnchannels(),f.getsampwidth(),f.getframerate()) != (2,2,rate):
            raise ValueError(f'{path} requires stereo 16-bit PCM at {rate} Hz')
        return np.frombuffer(f.readframes(f.getnframes()),dtype='<i2').reshape(-1,2)/32768.


def axis(d):
    return np.arange(round(rate*d)) / rate


def power(x):
    return np.sqrt(np.mean(x*x))


def unit(x):
    return x / (np.max(np.abs(x)) + 1e-12)


def window(x):
    a = np.clip(x,0,1)
    return a*a*(3-2*a)


def noise(t, lo, hi):
    f = np.fft.rfftfreq(len(t),1/rate)
    filt = 1/np.sqrt(1+(lo/(f+.01))**6) / np.sqrt(1+(f/hi)**8)
    a = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * filt,n=len(t))
    return a / power(a)


def curve(t, pairs):
    x,y = zip(*pairs)
    return np.interp(t,x,y)


def pitch(note):
    if isinstance(note,str):
        note = 12*(int(note[-1])+1) + {'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}[note[0]] + ('#' in note)
    return 440 * 2**((note-69)/12)


def at(beat):
    b = np.floor(beat)
    rem = beat-b
    return .024 + secs*(b+np.interp(rem,[0,.5,1],[0,.516,1]))


def add(stem, offset, sound, volume=1, pan=0):
    # Fold notes that hang over the downbeat into the front of the loop.
    dest = stems[stem]
    start = int(round(offset*rate)) % len(dest)
    end = min(len(dest)-start,len(sound))
    angle = (pan+1)*pi*.25
    chunk = sound[:,None] * (volume*np.array([np.cos(angle),sin(angle)]))
    dest[start:start+end] += chunk[:end]
    if end < len(chunk):
        dest[:len(chunk)-end] += chunk[end:]


# Vibrating string with a damped, slightly dispersive harmonic series.
# The pick has a separate impact and a resonant box with a short decay.
def string(freq, gate, kind):
    bass = kind=='bass'
    lead = kind=='mandolin'
    attack = u(.002,.0039) if not bass else .009
    release = .12 if bass else (.18 if lead else .09)
    t = axis(gate+release)
    f = freq * 2**(u(-2.5,2.5)/1200)
    bend = (.008 if not bass else .024)*.034*(1-exp(-t/.034))
    phase = tau*f*(t + bend + .00004*sin(tau*u(4.7,5.3)*t)*window((t-.085)/.22))
    point = u(.24,.32) if bass else u(.11,.21)
    body = u(.7,.85)
    width = u(.018,.034)
    stretch = .000026 if lead else .000042
    damping = (.33 if bass else (.38 if lead else .245))*u(.85,1.1)
    y = np.zeros_like(t)
    for i in range(1, min(40,int(10000/f))):
        hz = f*i
        pickup = sin(i*pi*point) * sin(i*pi*body) * np.sinc(i*width)
        contour = .78 + .5*exp(-((hz-370.)/90.)**2)+.28*exp(-((hz-852.)/165.)**2)
        contour *= 1/np.sqrt(1+(hz/(1200 if bass else (4150 if lead else 3080)))**3)
        amp = pickup * contour * u(.8,1.22) / i**(1.56 if bass else 1.32)
        decay = (1+.12*i+.009*i*i)/damping
        y += amp*sin(phase*i*(1+stretch*i*i)**.5 + u(-.18,.18))*exp(-t*decay)
    y = unit(y*window(t/attack))
    # Bridge thunk and pick rasp.
    for hz, amt in ([(91,.2),(172,.1),(327,.085)] if bass else [(204,.105),(436,.082),(720,.05)]):
        y += amt*sin(tau*hz*t*(1.012+.045*exp(-t/.008)))*exp(-t/.024)
    y += (.044 if bass else .058)*noise(t,550 if bass else 1400,2100 if bass else 5400)*exp(-t/.009)
    return y * window(t/.0012) * window((gate+release-t)/release)


def foot(beat, v):
    t = axis(.32)
    y = sin(tau*(54*t+2.3*(1-exp(-t/.022))))*exp(-t/.079)
    y += .23*noise(t,90,670)*exp(-t/.025)+.068*noise(t,900,3200)*exp(-t/.009)
    add('kit',at(beat)-.003,y*window(t/.002)*window((.32-t)/.04),v)


def tap(beat, v):
    t = axis(.24)
    x = (.62*sin(2*pi*198*t)+.31*sin(2*pi*339*t)+.15*sin(2*pi*811*t))*exp(-t/.029)
    x += .41*noise(t,440,3280)*exp(-t/.044) + .17*noise(t,2400,7650)*exp(-t/.027)
    x += .14*noise(t,260,1440)*exp(-t/.061)
    add('kit',at(beat)+u(.002,.011),x*window(t/.0023)*window((.24-t)/.04),v,.17)


def cymbal(beat, vol):
    a = axis(1.28)
    y = noise(a,4400,12800)*.68+noise(a,1800,5700)*.32
    y *= exp(-a/.233)*window(a/.004)*window((1.28-a)/.17)
    add('brush',at(beat),y,vol,-.27)


# Comet Run, 40 measures in D minor with the bright B-natural of Dorian.
# Every row spans eight swung eighths. Dashes hold, dots breathe. The melody
# instrument changes at each double bar and occasionally within a phrase.
bars = [
    # Whistle the hook. A little surf guitar answers in the fourth bar.
    ('Dm',    'A4 D5 - A4 F5 - E5 D5'),
    ('C',     'E5 - C5 - - . G4 A4'),
    ('G6',    'B4 D5 - B4 G5 - F5 D5'),
    ('Dm',    'A4 - D5 - . . . .'),
    ('F',     'A4 C5 - A4 F5 - E5 C5'),
    ('G6',    'B4 D5 - B4 E5 - - .'),
    ('Bb A7', 'D5 - F5 D5 E5 C#5 A4 -'),
    ('Dm',    'D5 - - - . . . .'),
    # Long scale electric guitar, brushed strings and palm mutes.
    ('Dm',    'D3 D3 A3 D4 - C4 A3 F3'),
    ('Dm',    'A3 - D4 - . F4 E4 D4'),
    ('C',     'C4 G3 C4 E4 - G4 E4 C4'),
    ('C',     'G3 - C4 - - . . .'),
    ('G6',    'G3 G3 D4 G4 - F4 D4 B3'),
    ('Dm',    'A3 D4 - A3 F4 E4 D4 A3'),
    ('Bb',    'F3 A#3 D4 F4 - D4 A#3 D4'),
    ('A7',    'E4 - C#4 - A3 - . .'),
    # Open sky. A pedal steel swells under longer whistle calls.
    ('F',     'C5 - - A4 C5 - F5 -'),
    ('C',     'E5 - - - . . G4 C5'),
    ('Gm',    'D5 - F5 - A#4 - G4 -'),
    ('Dm',    'A4 - - - - . . .'),
    ('Bb',    'F5 - D5 - - A#4 A4 G4'),
    ('F',     'A4 C5 F5 - - . C5 A4'),
    ('Gm',    'A#4 - D5 - G5 - F5 D5'),
    ('A7',    'E5 - - . C#5 - - .'),
    # Guitar chase. Tremolo and a four-note climb back to the hook.
    ('Dm',    'D4 - D4 D4 A3 D4 F4 E4'),
    ('A7',    'C#4 E4 - C#4 A3 - E3 A3'),
    ('Dm',    'D4 - F4 A4 - F4 E4 D4'),
    ('Dm C',  'F4 - D4 - G4 - E4 -'),
    ('Bb',    'F4 - D4 - A#3 F4 D4 A#3'),
    ('Gm',    'G3 A#3 D4 G4 - F4 D4 A#3'),
    ('A7',    'A3 - E4 - C#4 - A3 -'),
    ('A7',    'E3 E3 A3 A3 C#4 C#4 E4 E4'),
    # The whistle returns over alternating octaves on the baritone.
    ('Dm',    'A4 D5 - A4 F5 - E5 D5'),
    ('C',     'E5 - C5 - - . G4 A4'),
    ('G6',    'B4 D5 - B4 G5 - F5 D5'),
    ('Dm',    'A4 - D5 - . F5 E5 D5'),
    ('F',     'A4 C5 - A4 F5 - G5 A5'),
    ('G6',    'G5 - D5 B4 E5 - - .'),
    ('Bb',    'F5 - D5 - A#4 D5 F5 D5'),
    ('A7',    'E5 - C#5 A4 - . . .'),
]
# Root on bass, four-note guitar voicing. C# in the A7 resolves up to D.
chords = {
    'Dm': (38, 50,57,62,65), 'C': (36,48,55,60,64),
    'G6': (31, 50,55,59,64), 'A7': (33,52,55,61,64),
    'F': (41,48,53,57,65), 'Bb': (34,50,53,58,65),
    'Gm': (31,50,55,58,62)
}


def pitch_index(p):
    return round(69+12*np.log2(pitch(p)/440))


def harmony(i,shift):
    keys = bars[i % len(bars)][0].split()
    return chords[keys[-1] if shift>=2 else keys[0]]


def pitches(tokens):
    notes = tokens.split()
    for j,note in enumerate(notes):
        if note in ('.','-'): continue
        end = j+1
        while end<len(notes) and notes[end]=='-': end += 1
        yield j*.5, end*.5, pitch_index(note)


def whistle(beat, tokens, level=1., pan=.07):
    # A continuous column of air connects slurred notes. Glide on the way
    # into a pitch, keep the center stable, then let the ends fall away.
    seq=list(pitches(tokens))
    start=at(beat)
    t=axis(at(beat+.5*len(tokens.split()))-start+.084)
    breath=np.zeros_like(t)
    cents=np.zeros_like(t)
    note=np.full_like(t,float(seq[0][2]))
    last_pitch=seq[0][2]
    for k,(b,e,p) in enumerate(seq):
        begin=at(beat+b)-start
        end=at(beat+e)-start
        join=(k>0 and b==seq[k-1][1])
        legato=(k+1<len(seq) and e==seq[k+1][0])
        mask=(t>=begin)&(t<end+(.0 if legato else .076))
        a=t[mask]-begin
        hold=end-begin
        scoop=np.clip(last_pitch-p,-6.5,6.5) if join else -1.1
        note[mask]=p+scoop*(1-window(a/(.046 if join else .058)))
        vib=window((a-.064)/.115)
        cents[mask]=u(-4.5,3.)+vib*12.*sin(tau*5.64*a+.28)
        if not legato: cents[mask]-=48*window((a-hold+.041)/.087)
        strength=1. if b%1==0 else .88
        if join:
            attack=.72+.28*window(a/.029)
        else:
            attack=window(a/.036)
        if legato:
            release=1.-.28*window((a-hold+.034)/.034)
        else:
            release=window((hold+.073-a)/.115)
        breath[mask]=strength*attack*release
        last_pitch=p
    cents+=2.6*noise(t,3,31)+2.*sin(tau*2.7*t)
    f=440*2**((note-69+cents/100)/12.)
    phase=tau/rate*np.cumsum(f)
    pure=sin(phase)+.142*sin(phase*2+.34)+.042*sin(phase*3-.91)
    # Air at the lip is strongest just as the whistle starts and stops.
    air=noise(t,1300,5700)*.074+noise(t,590,1590)*.033
    y=breath*(pure*(.98+.024*sin(tau*4.8*t))+air*(2.-breath))
    add('whistle',start+.004,y,level,pan)


def twang(beat, note, gate, v, pan=-.14, slide=0., muted=False):
    # A light pick close to the bridge excites a bright harmonic series.
    # Increase inharmonicity and damping towards the high string modes.
    t=axis(gate+.113)
    hz=pitch(note)*2**(u(-3.,3.)/1200.)
    bend=slide*(1-window(t/.093))+.37*exp(-t/.024)
    bend+=.135*sin(tau*5.17*t)*window((t-.093)/.21)
    phase=np.cumsum(hz*2**(bend/12))*tau/rate
    y=np.zeros_like(t)
    pos=u(.094,.13)
    for h in range(1,min(23,int(8600/hz))):
        amp=sin(h*pi*pos)*sin(h*pi*.119)/h**1.28
        form=.82+.83*exp(-((h*hz-1340)/590.)**2)
        dec=(2.36+.41*h+.051*h*h)+(12.5 if muted else 0.)
        y+=amp*form*exp(-t*dec)*sin(phase*h*np.sqrt(1.+.000043*h*h))
    y=unit(y)+.103*exp(-t/.28)*sin(phase)
    pick=noise(t,1010,4850)*exp(-t/.008)
    y=np.tanh(1.62*y+.114*pick)*window(t/.0014)*window((t[-1]-t)/.111)
    y*=.915+.085*sin(tau*5.48*t+.8)
    add('surf',at(beat)+u(-.005,.003),y,v,pan)


def chords_and_bass(i):
    b=4*i
    # Short, dry strums on the offbeats are separated from the electric
    # guitar by their position in the stereo field and their attack.
    for j,(shift,velocity) in enumerate([(0,.55),(.5,.34),(1.5,.75),(2.5,.39),(3.5,.74)]):
        if i in (7,15,23,31,39) and shift>2: continue
        if 16<=i<=19 and j not in (0,3): continue
        notes=harmony(i,shift)[1:]
        if j%2: notes=notes[1:][::-1]
        for k,p in enumerate(notes):
            x=string(pitch(p),.133 if j else .206,'guitar')
            add('rhythm',at(b+shift)+.006*k,x,velocity*u(.93,1.04),.43)
    # Syncopated bass, little chromatic pickups only on a change of chord.
    root=harmony(i,0)[0]
    second=harmony(i,2)[0]
    next_root=harmony(i+1,0)[0]
    pattern=[(0,root,.89,1.),(1,root+7,.37,.59),(1.5,root+12,.37,.68),
             (2,second,.69,.92),(2.75,second+7,.39,.51),(3.5,next_root-1,.36,.61)]
    if i%2:
        pattern=[(0,root,.71,1.),(.75,root,.26,.47),(1.5,root+7,.38,.72),
                 (2,second,.74,.96),(3,second+7,.41,.63),(3.5,second+12,.37,.58)]
    if 16<=i<20: pattern=[(0,root,1.44,1.),(2,second,.78,.86),(3.,second+7,.65,.64)]
    if i in (7,15,23,31,39):
        pattern=[(0,root,.82,1.),(1.5,root+7,.39,.67),(2,second,.55,.92)]
    for shift,p,gate,v in pattern:
        t=axis(gate*secs+.12)
        f=pitch(p)
        q=tau*f*(t+.00095*(1-exp(-t/.024)))
        x=(sin(q)+.39*sin(2*q-.38)*exp(-t/.15)+.23*sin(3*q)*exp(-t/.064))
        x+=.12*sin(5*q+.25)*exp(-t/.051)+noise(t,450,1650)*.047*exp(-t/.014)
        x*=window(t/.006)*exp(-t/1.08)*window((t[-1]-t)/.119)
        add('bass',at(b+shift)-.003,x,v)


def steel_and_stars(i):
    b=4*i
    # A volume-pedal chord blooms in from the sides. A detuned pair of
    # overtones on each pitch beats gently against the neighboring string.
    for part,p in enumerate(harmony(i,0)[1:]):
        t=axis((2. if i in (6,27) else 4.)*secs+.47)
        f=pitch(p)
        porta=(.0098 if part==2 else .0017)*(1-exp(-t/.14))
        phase=tau*f*(t-porta+.000062*sin(tau*4.73*t))
        dry=.8*sin(phase)+.29*sin(2.*phase)+.123*sin(3.*phase+.2)
        x=dry+.52*sin(phase*1.005+.75)+.14*sin(phase*2.012)
        x*=window(t/.285)*window((t[-1]-t)/.67)*(.95+.05*sin(tau*2.5*t))
        add('pedal',at(b),x,1. if 16<=i<24 else .41,[-.6,.48,-.25,.65][part])
    # A small FM glint, sent through a dotted-eighth echo.
    if i in (3,7,11,15,16,17,18,19,20,21,22,23,27,31,33,35,37,39):
        for k,step in enumerate([2.25,2.75,3.,3.5]):
            if i<16 and k==0: continue
            t=axis(.77)
            p=harmony(i,step)[[2,4,3,2][k]]+12
            phase=tau*pitch(p)*t
            x=sin(phase+.68*exp(-t/.062)*sin(phase*2.009))
            x*=exp(-t/.161)*window(t/.006)*window((t[-1]-t)/.13)
            add('stars',at(b+step),x,[.34,.69,.53,.34][k],.44 if k%2 else -.51)


def melody(i):
    b=i*4
    phrase=bars[i][1]
    assert len(phrase.split())==8
    if i<8 or 16<=i<24 or i>=32:
        whistle(b,phrase)
        if i in (3,7,19,39):
            for k,p in enumerate({3:[57,53,50],7:[50,48,45],19:[57,60,62],39:[45,49,52]}[i]):
                twang(b+2.5+.5*k,p,.155,.87,-.19,slide=-.73 if k==0 else 0)
        elif i not in range(16,24):
            for step in [0.,.5,1.5,2.5,3.]:
                p=harmony(i,step)[0]+12
                twang(b+step,p+(7 if step in (.5,2.5) else 0),.126,.52,-.31,muted=True)
        if i>=32:
            for a,e,p in pitches(phrase):
                if a%1==0: twang(b+a,p-12,.223,.58,-.29)
    else:
        for a,e,p in pitches(phrase):
            reps=2 if 24<=i<=29 and e-a>=1 else 1
            for j in range(reps):
                twang(b+a+.25*j,p,(e-a)*secs-.063 if j==reps-1 else .068,
                      .98 if not a%1 else .8,-.16,slide=-1.72 if a==0 and i%2==0 and j==0 else 0.)
        if i in (11,15,27,31):
            phrase={11:'G4 C5 E5 -',15:'A4 C#5 E5 -',27:'G5 - E5 -',31:'A4 C#5 E5 C#5'}[i]
            whistle(b+2.,phrase,.76,.18)


def skin(beat,hz,v,pan,open_hit=False):
    # Coupled head and shell modes, plus a short downward bend as the
    # skin relaxes after impact. A muted slap has more high end.
    t=axis(.29 if open_hit else .17)
    q=tau*hz*(t+.00198*(1-exp(-t/.013)))
    d=.102 if open_hit else .042
    x=sin(q)*exp(-t/d)+.51*sin(1.492*q+.52)*exp(-t/(d*.88))
    x+=.32*sin(2.136*q)*exp(-t/(d*.41))+.14*sin(3.212*q)*exp(-t/.019)
    x+=(.18 if open_hit else .41)*noise(t,610,4180)*exp(-t/.016)
    x*=window(t/.0013)*window((t[-1]-t)/.045)
    add('hands',at(beat)+u(-.006,.009),x,v,pan)


def clap(beat,v):
    t=axis(.135)
    for j in range(4):
        x=noise(t,670,2800)+.47*noise(t,2150,6900)
        x*=window(t/.0014)*exp(-t/u(.009,.021))*window((.135-t)/.044)
        add('hands',at(beat)+u(-.005,.003)+j*.009,x,.38*v,[-.45,.05,.38,-.21][j])


def percussion(i):
    b=4*i
    if i in (0,8,16,24,32): cymbal(b,.68)
    sparse=16<=i<20
    foot(b,1.)
    if not sparse:
        foot(b+2,.92)
        if i%4 in (1,2): foot(b+1.5,.57)
        if i%4==0: foot(b+2.75,.57)
    for j in [1,3]:
        if j==3 and i%8==7: continue
        if sparse and j==1: continue
        tap(b+j,.61 if j==1 else .68)
        if i<8 or i>=20: clap(b+j,.63)
    # Left hand muted, right hand answering on a lower open drum.
    if not sparse:
        skin(b+.75,279,.32,-.42)
        skin(b+1.5,174,.55,.32,True)
        skin(b+2.25,271,.27,-.38)
        skin(b+2.75,308,.48,-.39)
    if i%4==3:
        for j,p in enumerate([298,261,219,174]):
            skin(b+3+.25*j,p,.51+.072*j,.52-.32*j,True)
    else:
        skin(b+3.5,176,.56,.26,True)
    for j in range(8):
        if sparse and not j%2: continue
        t=axis(.116)
        maraca=noise(t,3650,10910)+.24*noise(t,1300,3570)
        maraca*=window(t/u(.004,.016))*exp(-t/u(.017,.028))*window((.116-t)/.034)
        add('brush',at(b+j*.5)+u(-.008,.007),maraca,.91 if j%2 else .46,
            -.39 if j%2 else .32)


def room(x, amount, tail, delay):
    # Circular convolution keeps the reverb tail across the loop boundary.
    a = axis(tail)
    y = np.zeros_like(x)
    for ch in range(2):
        ir = noise(a,180,4900)*window((a-delay)/.018)*exp(-6.9*a/tail)
        for dt in [delay,.027,.039,.064,.082]:
            ir[int(rate*(dt+u(.0003,.005)))] += u(5,11)
        ir /= np.linalg.norm(ir)
        mono = .64*x[:,ch]+.36*x[:,1-ch]
        wet = np.fft.irfft(np.fft.rfft(mono)*np.fft.rfft(ir,len(x)),len(x))
        y[:,ch] = wet
    return x+amount*y


def slap(stem, echoes):
    """Stereo tape reflections, wrapped at the bar line."""
    for delay,level in echoes:
        stem += level*np.roll(stem[:,::-1],round(delay*rate),axis=0)


def score():
    levels={'bass':-26.7,'kit':-27.9,'hands':-32.6,'brush':-38.,
            'rhythm':-30.9,'pedal':-34.,'whistle':-27.05,'surf':-27.7,'stars':-39.}
    stems.update({k:np.zeros((n,2),np.float32) for k in levels})
    assert abs(len(bars)*4*secs-length)<1e-7
    for i in range(len(bars)):
        melody(i)
        chords_and_bass(i)
        steel_and_stars(i)
        percussion(i)
    # Short slapback on the electric part, a broader high-desert echo on
    # the whistle and pinpoints of delayed starlight between the replies.
    slap(stems['surf'],[(.095,.265),(.297,.132)])
    slap(stems['whistle'],[(.3,.182),(.6,.092)])
    slap(stems['stars'],[(.3,.396),(.6,.24)])
    music=np.zeros((n,2),dtype=np.float32)
    for k,db in levels.items():
        x=stems.pop(k)
        if k=='surf':
            x=room(x,.313,1.32,.015)
        if k=='whistle':
            x=room(x,.264,1.67,.021)
        music+=x*(10**(db/20)/power(x))
    music=room(music,.122,.6,.009)
    music-=np.mean(music,axis=0)
    music*=.128/power(music)
    write(out/'carved.wav',.663*np.tanh(music/.663))


# Vehicle layers. Carrier periods close on integer cycles, even for the
# half-speed cam. FFT noise and circular rolls preserve that periodicity.
def driving():
    rng.bit_generator.state = np.random.default_rng(53190).bit_generator.state

    def loop(name,x,target):
        x -= np.mean(x,axis=0)
        # Soft peaks leave space for overlapping karts and the countdown.
        x = .82*np.tanh(x * (target/.76/power(x)))
        write(out/'sounds'/(name+'.wav'),x)

    def motor(t,cycles):
        # Unevenly spaced exhaust pulses, a quieter return stroke, intake
        # rasp and a couple of early reflections from the chassis.
        phase=tau*cycles*(np.arange(len(t))/len(t))
        phase+=.33*noise(t,.8,4.)+.082*noise(t,4.,16.)+.012*noise(t,12.,68.)
        pressure=.95+.095*noise(t,1.,28.)+.15*sin(.5*phase-.6)
        piston=sin(phase+.39*sin(phase-.65))
        bark=.61*piston+.32*sin(phase*.5+.1)+.33*sin(2*phase-.48)
        bark+=.183*sin(3*phase+.15)+.107*sin(4*phase-.67)+.088*sin(phase*1.5+.54)
        bark+=sum(.65*sin(i*phase+u(-.45,.45))/i for i in range(5,13))
        exhaust=np.tanh(pressure*bark*1.35)
        puff=(.5+.5*sin(phase+.7))**4
        exhaust+=(.108+.268*puff)*noise(t,122,962)+.043*noise(t,1055,2640)
        exhaust+=.18*np.roll(exhaust,154)-.092*np.roll(exhaust,281)
        return exhaust,phase

    a=axis(3.5)
    body,_=motor(a,280)
    loop('engine',np.column_stack((body+.074*noise(a,190,820),
                                    np.roll(body,2)+.08*noise(a,215,785))),.278)

    # A separately mixed valve train under power. Keep the idle gentle.
    a=axis(2.75)
    shaft=tau*80.*a+.087*noise(a,2.,11.)
    valve=(.5+.5*sin(shaft*2))**9
    teeth=.24*sin(shaft*3+.71)+.168*sin(shaft*4.5)+.086*sin(shaft*7.5+.19)
    teeth+=.124*sin(shaft*6.25+.42*noise(a,3,39))
    teeth+=(.197+.46*valve)*noise(a,590,2060)+.121*noise(a,222,591)
    teeth*=.95+.111*noise(a,1.,12.)
    loop('valves',np.column_stack((teeth,np.roll(teeth,5))),.218)

    # Different engines on the two sides. A quiet, delayed crossfeed into
    # the opposite ear keeps pass-bys readable in headphones and on mono.
    for side,cycles,duration in [('rival_l',254,2.7),('rival_r',294,3.4)]:
        t=axis(duration)
        y,p=motor(t,cycles)
        y=.69*y+.165*sin(2.5*p+.51)+.083*sin(5*p+.03)
        y+=.303*noise(t,140,1010)+.089*noise(t,810,3200)
        y*=.94+.113*noise(t,.66,5.)
        other=.237*np.roll(y,19)+.094*np.roll(y,28)
        pair=np.column_stack((y,other))
        loop(side,pair if side=='rival_l' else pair[:,::-1],.209)

    # Tire wash. Sand, small gravel and the more continuous hard surface
    # sound are mixed independently so a shoulder crossing has an edge.
    for surface,duration,grains in [('road',2.83,94),('sand',3.21,492)]:
        a=axis(duration)
        soft=surface=='sand'
        stems['tires']=np.zeros((len(a),2))
        for side in (-.83,.83):
            rumble=noise(a,72,398)*.55+noise(a,381,1410)*.31
            grit=noise(a,1080,4270)+.39*noise(a,2870,7620)
            roll=rumble+(grit*(.53 if soft else .192))
            roll*=1+(.244 if soft else .111)*noise(a,3.,17.)
            add('tires',0,roll,.89,side)
        for i in range(grains):
            z=axis(.036)
            hz=u(634,2900)
            speck=sin(tau*hz*z)*exp(-z/.0041)
            speck+=noise(z,1380,6070)*exp(-z/u(.002,.008))
            speck*=window(z/.00065)*window((.036-z)/.006)
            add('tires',u(0,duration),speck,u(.122,1.49 if soft else .72),u(-.98,.98))
        loop(surface,stems.pop('tires'),.224)

    # Two slipping rubber resonances have distinct periods. Noise softens
    # the upper note so sustained corners don't turn into a steady whistle.
    a=axis(2.82)
    ph=tau*np.arange(len(a))/len(a)
    slip=4.6*noise(a,2.,9.)+.47*noise(a,9.,77.)
    chatter=.67+.164*noise(a,1.5,10.)
    y=chatter*(.51*sin(1303*ph+slip)+.201*sin(2078*ph-1.56*slip))
    y+=.58*noise(a,191,970)+.44*noise(a,700,2480)
    y*=.94+.154*noise(a,3.,26.)
    loop('drift',np.column_stack((y+.277*noise(a,1450,4220),
                                   np.roll(y,9)+.277*noise(a,1170,4010))),.237)
    a=axis(2.12)
    air=.76*noise(a,68,225)+.47*noise(a,185,560)
    loop('rush',np.column_stack((air+.42*noise(a,265,2390),
                                  air+.42*noise(a,230,2130))),.235)


# Tuned wood, reeds and bell partials carry the animation cues above the engine.
def block(start, note, v, pan):
    a = axis(.31)
    hz = pitch(note)
    phase = tau*hz*(a + .00091*(1-exp(-a/.005)))
    wood = sin(phase)*exp(-a/.063)
    wood += .41*sin(2.64*phase)*exp(-a/.022) + .19*sin(4.09*phase)*exp(-a/.014)
    wood += .24*noise(a,510,2450)*exp(-a/.009)
    add('items',start,wood*window(a/.0017)*window((.31-a)/.038),v,pan)


def gleam(start, note, decay, v, pan):
    a = axis(1.24)
    f = pitch(note)
    phase = tau*f*(a+.000008*sin(tau*5.2*a))
    bell = (.82*sin(phase)+.18*sin(phase*1.0031))*exp(-a/decay)
    bell += .18*sin(phase*2.014)*exp(-3*a/decay)
    bell += .08*sin(phase*3.74)*exp(-10*a/decay)
    y = bell*window(a/.005)*window((1.24-a)/.093)
    add('items',start,y,v,pan)
    add('items',start+.079,y,.135*v,-pan*.81)


def honk(offset,duration,f):
    a = axis(duration+.175)
    # A double squeeze bulb with a reed note bending under air pressure.
    pressure = window(a/.029)*window((duration+.03-a)/.066)
    base = f * (1-.064*exp(-a/.01)+.012*sin(pi*a/duration)-.062*window((a-duration+.044)/.084))
    base += 1.25*noise(a,4,27)
    p = np.cumsum(base)*tau/rate
    reed = .72*sin(p)+.47*sin(2*p-.61)+.38*sin(3*p+.1)+.13*sin(4*p+.2)+.06*sin(5*p)
    y = np.tanh(reed*1.43)*pressure + .085*noise(a,470,2900)*window(a/.012)*exp(-a/.089)
    add('items',offset,y,1,-.47)
    add('items',offset+.067,y,.17,.42)


def foley():
    rng.bit_generator.state = np.random.default_rng(72943).bit_generator.state
    def start():
        stems['items'] = np.zeros((rate*3,2))

    def save(name,duration,peak):
        x = room(stems.pop('items'),.173,.45,.016)
        a = axis(duration)
        x = x[:len(a)]
        x *= (window(a/.0012)*window((duration-a)/min(.164,duration*.2)))[:,None]
        write(out/'sounds'/(name+'.wav'),unit(x)*peak)

    start()
    block(.0,'D4',.56,-.23)
    block(.068,'A4',1.,.12)
    gleam(.096,'D6',.132,.35,.27)
    save('pickup',.68,.215)

    # Each leaf gets its own fold sound. Paper fibers rustle across the stereo field.
    start()
    for dt,note,vol,pan in [(.012,'D5',.109,-.19),(.126,'F5',.076,.09),(.268,'A5',.091,.32)]:
        gleam(dt,note,.24,vol,pan)
    for j in range(14):
        a = axis(.145)
        fold = noise(a,1330,5200)*.67+noise(a,460,1970)*.42
        fold *= window(a/.013)*exp(-a/u(.019,.044))*window((.145-a)/.032)
        add('items',.018+j*.027,fold,.031,u(-.73,.73))
    save('canopy',1.39,.19)

    start()
    for dt,note,vol,pan in [(0,'E5',.092,.39),(.112,'A5',.088,.18),
                            (.203,'C#6',.078,-.17),(.271,'E6',.072,-.43),
                            (.334,'A6',.053,-.09)]:
        gleam(dt,note,.168,vol,pan)
    for j,(note,pan) in enumerate([('E6',.51),('A5',-.58),('F6',.47),('A5',-.49)]):
        gleam(.58+.192*j,note,.116,.021,pan)
    save('firefly',1.73,.17)

    start()
    a = axis(.75)
    push = window(a/.057)*exp(-a/.197)*window((.74-a)/.17)
    for j,pan in enumerate([-.64,.64]):
        air = noise(a,70,403)*.52+noise(a,210,1970)*.36+noise(a,2400,5800)*.12
        bend = tau*((71+5*j)*a+337*a*a+92*a**3)
        whoom = .38*sin(bend)+.2*sin(2*bend)
        add('items',j*.019,(air+whoom)*push,1.,pan)
    block(0,'D3',.64,0)
    gleam(.047,'D5',.111,.28,-.12)
    gleam(.104,'A5',.164,.19,.29)
    save('boost',.94,.28)

    start()
    a = axis(.47)
    spring = sin(tau*(130*a+224*a*a))*exp(-a/.081)
    add('items',0,spring*window(a/.009)*window((.47-a)/.04),.97,.06)
    add('items',0,noise(a,240,1240)*sin(pi*a/.47)**2,.17,-.26)
    save('hop',.57,.173)

    # Four small suspension knocks and a trailing scatter of dirt.
    start()
    a=axis(.466)
    for j,pan in enumerate([-.56,.49,.31,-.38]):
        f=[81.,72.,98.,89.][j]
        thud=sin(tau*(f*a+2.13*(1-exp(-a/.017))))*exp(-a/.079)
        thud+=.58*noise(a,97,557)*exp(-a/.062)+.268*noise(a,840,3810)*exp(-a/.021)
        onset=[0.,.017,.065,.086][j]
        add('items',onset,thud*window(a/.0019)*window((.466-a)/.04),1. if j<2 else .39,pan)
    for k in range(72):
        z=axis(.051)
        x=(sin(tau*u(268,1500)*z)+.78*noise(z,1100,6830))*exp(-z/u(.003,.013))
        add('items',rng.exponential(.087),x*window(z/.0015),u(.079,.335),u(-.94,.94))
    save('land',.63,.381)

    # A padded bumper compresses first, then the frame and fasteners answer.
    # The fast metallic taps separate a side knock from a two-axle landing.
    start()
    z=axis(.322)
    thud=sin(tau*(109*z+1.48*(1-exp(-z/.011))))*exp(-z/.046)
    thud+=.467*noise(z,137,1010)*exp(-z/.025)
    thud+=.388*noise(z,1330,5920)*exp(-z/.007)
    add('items',0.,thud*window(z/.00075)*window((.322-z)/.031),1.,.0)
    for dt,hz,v,pan in [(0.007,341.,.61,-.23),(.017,711.,.307,.33),(.049,573.,.31,.13),(.097,421.,.171,-.28)]:
        ring=(sin(tau*hz*z)+.36*sin(tau*1.63*hz*z))*exp(-z/.038)
        ring+=noise(z,570,3150)*exp(-z/.009)
        add('items',dt,ring*window(z/.00069)*window((.322-z)/.021),v,pan)
    save('bump',.37,.442)

    start()
    block(.0,'A4',.67,.04)
    gleam(.01,'A4',.086,1.,0.)
    save('tick',.33,.24)

    start()
    honk(.0,.166,pitch('D4'))
    honk(.008,.186,pitch('A4'))
    gleam(.04,'D6',.154,.78,.18)
    save('go',.61,.292)

    start()
    block(0,'D4',.48,-.22)
    for j,note in enumerate(['D5','A5','D6']):
        gleam(.052+j*.091,note,.226,.64,-.21+.21*j)
    save('lap',1.25,.225)

    start()
    # A short finish fanfare with a double squeeze of the bulb.
    for j,note in enumerate(['D4','F4','A4','C5','A4','D5']):
        add('items',.15*j,string(pitch(note),.138 if j<5 else .56,'mandolin'),.94,-.22)
        gleam(.15*j,pitch_index(note)+12,.12 if j<5 else .34,.44,.17)
    honk(.89,.12,pitch('D4'))
    honk(1.073,.24,pitch('A4'))
    save('finish',1.94,.305)
    power_foley(start,save)


def power_foley(start,save):
    """Distinct power gestures and three related, short Momentum notes."""
    # The instrument seed is independent of the music and vehicle effects.
    rng.bit_generator.state=np.random.default_rng(793114).bit_generator.state

    def sweep(offset,duration,low,high,level,pan,tail=.42):
        # A soft-edged pressure envelope follows a changing resonant pitch.
        t=axis(duration)
        p=tau*(low*t+(high-low)*t*t/(2*duration))
        y=sin(p)+.31*sin(2*p+.28)+.11*sin(3*p-.67)
        env=window(t/(duration*.13))*window((duration-t)/(duration*tail))
        add('items',offset,y*env,level,pan)

    def flurry(offset,duration,level,pan,bright=False):
        t=axis(duration)
        a=noise(t,610,3460) if bright else noise(t,98,716)
        b=noise(t,2130,7820) if bright else noise(t,582,1950)
        x=(.66*a+.33*b)*window(t/(duration*.21))*window((duration-t)/(duration*.87))
        add('items',offset,x,level,pan)

    def scatter(offset,duration,pan,level,count,wood):
        # Elastic stems chatter at a lower, less regular pitch than gravel.
        t=axis(.059)
        for _ in range(count):
            x=u(0.,1.)
            f=u(360,1150) if wood else u(786,2850)
            impact=sin(tau*f*t)+.46*sin(tau*f*2.38*t+.4)
            impact+=noise(t,1120,5750)*(.54 if wood else .82)
            impact*=window(t/.00062)*exp(-t/u(.0025,.009))*window((.059-t)/.014)
            add('items',offset+duration*x,impact,level*(1.-x*.71)*u(.4,1.),
                np.clip(pan+u(-.16,.16),-.89,.89))

    # Gust travels forward. The leading air pulse splits into two wider
    # streams, with a short reed tone between them as the cone opens.
    start()
    sweep(0.,.192,223.,68.,.62,0.,.68)
    flurry(.005,.34,.55,0.)
    for side in (-1.,1.):
        flurry(.033,.39,.38,side*.48)
        flurry(.116,.48,.28,side*.86,True)
        sweep(.059,.34,561.+side*9.,268.,.112,side*.47,.83)
    save('gust',.663,.299)

    # Stone Skipper. Grit rolls out under a hollow mineral tick. A single
    # bright, shorter impact changes sides, leaving a loose gravel tail.
    start()
    t=axis(.428)
    roll=noise(t,186,808)*(.53+.37*sin(tau*(36*t-13*t*t)))
    roll*=window(t/.012)*window((t[-1]-t)/.21)
    add('items',.0,roll,.256,-.17)
    for dt,hz,pan,v in [(.019,937.,-.28,.92),(.221,1450.,.44,.76)]:
        t=axis(.154)
        ring=sin(tau*hz*t)+.54*sin(tau*hz*1.93*t)+.17*sin(tau*hz*3.12*t)
        ring=ring*exp(-t/.023)+noise(t,1510,6740)*.51*exp(-t/.008)
        add('items',dt,ring*window(t/.00069)*window((t[-1]-t)/.02),v,pan)
        scatter(dt+.013,.185,pan,.254,21,False)
    sweep(.213,.151,870.,513.,.195,.22,.75)
    save('stone',.55,.337)

    # Tumbleweed falls off the rack and bounces away, turning as it goes.
    start()
    block(.008,'F3',.53,.0)
    block(.056,'D4',.27,.2)
    for j,(dt,pan) in enumerate([(.016,-.27),(.185,.33),(.318,-.22),(.426,.16),(.523,-.07)]):
        v=.831**j
        flurry(dt,.181,.176*v,pan,True)
        scatter(dt,.145,pan,.318*v,16,True)
        # Dry seed pods knock against the stalk as the bundle rolls.
        t=axis(.089)
        hz=646.-j*48
        clack=sin(tau*hz*t)+.72*sin(tau*hz*1.71*t)+.428*sin(tau*hz*2.43*t)
        clack*=window(t/.00083)*exp(-t/.012)
        add('items',dt,clack,.396*v,pan)
    save('weed',.752,.317)

    # Aurora Run starts with a low surge and opens into a wide, slowly
    # beating chord. Sustained upper partials distinguish it from Firefly.
    start()
    flurry(0.,.483,.197,0.)
    sweep(0.,.352,77.,224.,.39,.0,.84)
    for dt,note,pan,v in [(.012,'D4',-.21,.66),(.104,'A4',.46,.55),
                          (.196,'D5',-.6,.42),(.272,'E5',.32,.24)]:
        t=axis(1.28)
        f=pitch(note)
        p=tau*f*(t-.009*(1-exp(-t/.061))+.000086*sin(5.*tau*t))
        x=.63*sin(p)+.44*sin(1.004*p+.71)+.21*sin(2.005*p+.16)
        x*=window(t/.133)*window((1.28-t)/.838)*exp(-t/.934)
        add('items',dt,x,v,pan)
    gleam(.364,'A5',.264,.176,.1)
    save('aurora',1.485,.227)

    # Sunburst has two low, bright plucks with a little fan of light.
    # Keep the upper register clear for the arriving charge notes.
    start()
    for j,(note,pan) in enumerate([('D4',-.37),('A4',.34)]):
        x=string(pitch(note),.21,'mandolin')
        add('items',.123*j,x,.753,pan)
        flurry(.123*j,.234,.074,pan,True)
    sweep(.019,.159,142.,343.,.188,.0)
    gleam(.184,'D5',.164,.166,.12)
    save('sun',.703,.218)

    # Canopy collapses in a folded-leaf snap. Return two of its activation
    # pitches in reverse order with a muted, springy wooden resonance.
    start()
    block(.001,'D3',.92,-.02)
    sweep(.012,.093,142.,266.,.38,.06)
    block(.038,'D4',.461,-.17)
    for side in (-1.,1.):
        flurry(.021,.181,.21,side*.58,True)
        scatter(.073,.167,.52*side,.145,14,True)
    gleam(.031,'A5',.071,.33,-.19)
    gleam(.096,'F5',.109,.34,.18)
    save('block',.46,.327)

    # A hit gives a brief, descending rubber chirp and a dusty scuff.
    start()
    t=axis(.26)
    phase=tau*(126.*t+36.*(1.-exp(-t/.074)))
    chirp=np.tanh(1.17*sin(phase)+.34*sin(2.*phase+.15)+.28*noise(t,268,1230))
    chirp*=window(t/.004)*exp(-t/.119)*window((.26-t)/.081)
    add('items',.004,chirp,.84,-.04)
    block(.027,'A3',.427,.09)
    flurry(.027,.26,.21,.28,True)
    save('tag',.358,.291)

    # Firefly wake is a softer reply from the opposite side of the car.
    start()
    sweep(.0,.242,142.,245.,.19,.0)
    flurry(.004,.381,.089,-.32)
    for dt,note,pan,v in [(.032,'E5',-.42,.45),(.117,'A5',.39,.34),(.212,'E6',.06,.144)]:
        gleam(dt,note,.134,v,pan)
    save('wake',.672,.174)

    # Each banked level adds one degree of an ascending F-A-D motif.
    # The short offsets make a simultaneous two-charge refill a strum.
    for k,note in enumerate(['F5','A5','D6']):
        start()
        dt=.01+.047*k
        f=pitch(note)
        t=axis(.429)
        q=tau*f*(t+.00033*(1.-exp(-t/.004)))
        tine=sin(q)*exp(-t/(.059+.011*k))
        tine+=.28*sin(2.013*q)*exp(-t/.021)+.23*sin(.5*q)*exp(-t/.065)
        tine+=.19*noise(t,950,4600)*exp(-t/.005)
        add('items',dt,tine*window(t/.0015)*window((.429-t)/.096),.81,-.16+.16*k)
        block(dt,pitch_index(note)-24,.423,.0)
        if k==2:
            gleam(dt+.059,'A5',.094,.17,-.21)
        save('charge'+str(k+1),[.292,.362,.534][k],[.201,.205,.218][k])


# Frame-domain clutch, load and surface model. Keep in sync with music.gd.
def drive(sec,speed,drift,boost,skid=0.,loose=0.,air=0.,hit=0.,
          near_left=0.,near_right=0.,closing=0.,brake=0.,
          water=0.,wash=0.,damp=0.,frost=0.,bank_depth=0.,out_time=0.):
    arrays=np.broadcast_arrays(sec,speed,drift,boost,skid,loose,air,hit,
                               near_left,near_right,closing,brake,water,wash,damp,frost,bank_depth,out_time)
    tracks={name:np.zeros((2,arrays[0].size)) for name in ['score']+loops}
    last=-1.
    def sat(x):return min(1.,max(0.,x))
    def smooth(x):
        x=sat(x)
        return x*x*(3.-2.*x)
    for j,sample in enumerate(zip(*(a.flat for a in arrays))):
        t,s,d,b,sl,rough,lift,impact,l,r,approach,br,depth,wet,rain,frozen,bank,away=map(float,sample)
        s=min(52.,abs(s))
        if last<0. or t<last:
            prior=s
            gear=sum(s>=up for up in (11.5,23.,33.,40.5))
            throttle=accel=shift=kick=lock=0.
            slip=sand=touch=flight=left=right=doppler=0.
            spray=snow=tow=0.
            rpm=.585
            last=t-1/60
        dt=1/60 if t==last and s==0. else min(.125,max(0.,t-last))
        def smooth_to(a,z,tau):
            return a+(z-a)*(1.-math.exp(-dt/tau))
        v=sat(s/47.3)
        roll=smooth(s/8.)
        acceleration=(s-prior)/max(dt,.001)
        last=t
        prior=s
        accel=smooth_to(accel,max(-28.,min(27.,acceleration)),.079)
        slip=smooth_to(slip,sat(max(sl,d*.82,br*.61)),.041)
        sand=smooth_to(sand,sat(rough),.063)
        flight=smooth_to(flight,smooth(lift/.38),.038)
        touch=max(sat(impact),smooth_to(touch,0.,.098))

        # Recover applied load from acceleration and rolling resistance.
        # The downhill coast and a hard brake both close the intake.
        demand=sat(.22*roll+.24*v+.064*accel+.39*b+.17*slip+.14*sand)
        demand*=1.-.94*sat(br)
        throttle=smooth_to(throttle,demand,.064 if demand>throttle else .127)
        lock=max(0.,lock-dt)
        shift=smooth_to(shift,0.,.077)
        kick=smooth_to(kick,0.,.104)
        if lock==0. and flight<.32:
            if gear<4 and s>=(11.5,23.,33.,40.5)[gear]:
                gear+=1
                shift=1.
                lock=.145
            elif gear>0 and s<(9.,20.,29.5,37.25)[gear-1]:
                gear=min(gear-1,sum(s>=up for up in (11.5,23.,33.,40.5)))
                kick=1.
                lock=.145
        ratio=(.083,.051,.035,.028,.0235)[gear]
        target=.585+ratio*s+.179*throttle+.083*slip+.082*b
        target+=.209*flight+.107*kick-.085*shift-.119*touch
        rpm=smooth_to(rpm,max(.54,min(2.08,target)),.062 if target>rpm else .106)
        water_target=sat(depth+.22*wet+.28*rain)
        snow_target=sat(frozen*(.34+.51*bank+.21*sl))*(1.-water_target)
        spray=smooth_to(spray,water_target,.062)
        snow=smooth_to(snow,snow_target,.062)
        tow=smooth_to(tow,float(away>0.),.062)
        power=(1.-.54*shift)*(1.-.26*touch)*(1.-.83*tow)
        contact=roll*(1.-flight)
        dry=contact*(1.-.85*spray-.73*snow)
        grit=sat(.24*roll+.72*slip+.42*br+.24*v)

        # Use the change in proximity for the fly-by pitch reversal.
        # Signed closing speed sets its range. The two channels carry
        # independent synthesized engines, including crossfeed.
        entry=(max(l,r)-max(left,right))
        left=smooth_to(left,sat(l),.056)
        right=smooth_to(right,sat(r),.056)
        rel=max(-1.,min(1.,approach/20.))
        sweep=.03*rel+(.86+1.4*abs(rel))*entry
        doppler=smooth_to(doppler,max(-.19,min(.19,sweep)),.056)
        presence=(.17+.83*roll)*(.169+.074*abs(rel))
        other=.697+.602*v+doppler
        gains={
            'score':(1.,1.-.063*roll-.056*slip-.046*max(left,right)-.18*touch),
            'engine':(rpm,(.048+.047*roll+.071*throttle+.015*kick)*power),
            'valves':(rpm*1.009,(.015+.024*v+.089*throttle+.023*b)*power),
            'road':(.654+.651*v,(.032+.089*v)*dry*(1.-.71*sand)),
            'sand':(.68+.539*v+.096*slip,dry*(sand*(.079+.171*grit)+.116*touch)),
            'drift':(.771+.273*v+.117*slip+.052*math.sin(14.*t),.214*dry*slip*(1.-.704*sand)),
            'wash_run':(.72+.46*v,contact*spray*(.086+.103*v+.058*grit)),
            'snow_run':(.62+.56*v+.08*slip,contact*snow*(.122+.118*grit)),
            'rush':(.734+.422*v+.149*b,.063*v*v+.133*b+.118*flight),
            'rival_l':(max(.49,other+.048*left),presence*left),
            'rival_r':(max(.49,other+.061*right),presence*right)
        }
        for name,pair in gains.items():
            tracks[name][:,j]=pair
    return {k:tuple(v.reshape((2,)+arrays[0].shape)) for k,v in tracks.items()}


def offline(telemetry,destination):
    # At 60 fps every frame corresponds to 800 stereo samples.
    with open(telemetry,newline='',encoding='utf-8-sig') as f:
        rows = list(csv.DictReader(f))
    numbers = np.array([int(r['frame']) for r in rows])
    if not len(rows) or numbers[0]<0 or np.any(np.diff(numbers)<=0):
        raise ValueError('Use increasing, non-negative frame numbers')
    frames = np.arange(numbers[-1]+1)
    count = len(frames)*800
    names=['speed','drift','boost','skid','loose','air','hit',
           'near_left','near_right','closing','brake',
           'water','wash','damp','frost','bank_depth','out_time']
    if 'boost' not in rows[0] and 'surge' in rows[0]:
        names[2]='surge'
    controls=[np.interp(frames,numbers,[float(r.get(k) or 0) for r in rows]) for k in names]
    tracks=drive(frames/60,*controls)
    music=read(out/'carved.wav')
    mix=np.tile(music,(1+count//len(music),1))[:count]
    duck=tracks.pop('score')[1]
    for start in range(0,count,rate):
        end=min(start+rate,count)
        mix[start:end]*=np.interp(np.arange(start,end)/800,frames,duck)[:,None]
    sounds = {k:read(out/'sounds'/(k+'.wav')) for k in cues}
    for r,idx in zip(rows,numbers):
        for name in (r.get('cues') or '').split():
            if name not in sounds:
                raise ValueError(f'Unknown cue {name} at frame {idx}')
            start = idx*800
            end = min(count,start+len(sounds[name]))
            mix[start:end] += sounds[name][:end-start]
    # Continuously interpolate vehicle pitch and gain. Preserve each layer's
    # playback position across blocks, even when the driver lifts off.
    for name,(speeds,gains) in tracks.items():
        if not np.any(gains): continue
        source = read(out/'sounds'/(name+'.wav'))
        phase = 0.
        for start in range(0,count,rate):
            end = min(start+rate,count)
            f = np.arange(start,end)/800
            pos = phase+np.cumsum(np.r_[0.,np.interp(f,frames,speeds)])
            phase = pos[-1] % len(source)
            p = pos[:-1] % len(source)
            i = p.astype(np.int64)
            fade = (p-i)[:,None]
            sample = (1.-fade)*source[i]+fade*source[(i+1)%len(source)]
            mix[start:end] += sample*np.interp(f,frames,gains)[:,None]
    a = np.arange(min(round(.265*rate),count))/rate
    mix[:len(a)] *= window(a/.012)[:,None]
    mix[-len(a):] *= window(a[::-1]/.265)[:,None]
    # A soft ceiling catches overlapping cues without changing the steady mix.
    mix = np.sign(mix)*(np.minimum(abs(mix),.74)+.138*np.tanh(np.maximum(abs(mix)-.74,0)/.138))
    write(Path(destination),mix)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    cmd = parser.add_mutually_exclusive_group()
    cmd.add_argument('--effects-only',action='store_true')
    cmd.add_argument('--mix',nargs=2,metavar=('FRAMES_CSV','OUTPUT_WAV'))
    opt = parser.parse_args()
    if opt.mix:
        offline(*opt.mix)
    else:
        (out/'sounds').mkdir(exist_ok=True)
        if not opt.effects_only: score()
        driving()
        foley()
