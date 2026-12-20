#!/usr/bin/env python3
"""'Loose Gravel' — original Parkbound instrumental, 120 BPM, 20 bars.
Run with Python 3.12, numpy==2.3.5 and scipy==1.15.3. No sample library.
The eight string/drum buses, stereo room and master are synthesized in memory.
"""
from pathlib import Path
import sys
import wave
import numpy as np
from scipy import signal as s
from scipy.ndimage import uniform_filter1d, maximum_filter1d

sr=48000
N=40*sr
rng=np.random.default_rng(5720)
pi=np.pi
def time(d): return np.arange(round(sr*d))/sr
def rand(a,b): return rng.uniform(a,b)
def fuzz(a=.005): return rng.normal(0,a)
def filt(x,lo=0,hi=0,order=2):
    if lo: x=s.sosfilt(s.butter(order,lo,'highpass',fs=sr,output='sos'),x,axis=0)
    if hi: x=s.sosfilt(s.butter(order,hi,'lowpass',fs=sr,output='sos'),x,axis=0)
    return x
def norm(x): return x/(np.max(np.abs(x))+1e-9)
def noise(t,l,h): return norm(filt(rng.normal(size=len(t)),l,h))
def fade(t,d=.018): return np.minimum(1,(t[-1]-t)/d)**2
def bus(): return np.zeros((N,2))
kick,kit,hat,bass,rhythm,lead,reply,glue=[bus() for _ in range(8)]
def put(track,sec,x,amp,pan=0):
    a=round(sec*sr)
    start=max(0,-a)
    end=min(len(x),N-a)
    if end<=start: return
    target=track[a+start:a+end]
    wave=x[start:end]*amp
    target[:,0]+=wave*np.sqrt(1-pan)
    target[:,1]+=wave*np.sqrt(1+pan)
def play(track,beat,x,amp,pan=0,drift=.003):
    put(track,beat*.5+fuzz(drift),x,amp,pan)

# A drum head has a pitched attack, an inharmonic shell and a noisy strike.
def membrane(t,hz,bend,fall):
    return np.sin(2*pi*(hz*t+bend*fall*(1-np.exp(-t/fall))))
def thump(q,a=1):
    t=time(.48)
    body=membrane(t,54+fuzz(.52),115,.024)*np.exp(-t*10)
    click=noise(t,900,6200)*np.exp(-t*148)
    x=body+.20*click+.17*membrane(t,104,65,.02)*np.exp(-t*25)
    play(kick,q,np.tanh(x*1.55)*fade(t),a*.69,drift=.0008 if q else 0)
def snap(q,a=1,clap=True):
    t=time(.43)
    x=sum(w*membrane(t,h+fuzz(3),49,.009)*np.exp(-t*d) for w,h,d in
          [(1,181,21),(.65,322,34),(.28,513,32),(.28,779,52)])
    wire=noise(t,1570,10800)*(1+1.1*np.exp(-t*61))*np.exp(-t*14)
    bark=noise(t,430,2500)*np.exp(-t*27)
    play(kit,q+.012,np.tanh(.58*x+1.33*wire+1.18*bark)*fade(t),a*.58,-.07)
    if clap:
        for j in range(4):
            puff=noise(t,750,6100)*np.exp(-t*(92 if j<3 else 11.9))
            play(kit,q+.011+j*.018,puff*fade(t),a*.232,(-1)**j*.44,.0018)
def drum(q,h,a,pan):
    t=time(.58)
    x=membrane(t,h,62,.024)+.39*membrane(t,1.54*h,30,.018)+noise(t,600,6700)*np.exp(-t*56)
    play(kit,q,np.tanh(x*.99)*np.exp(-t*9.3)*fade(t),a*.60,pan)
def metal(q,a,decay=.044,pan=.32):
    t=time(min(1.98,decay*6.1))
    r=noise(t,5100,15300)
    rings=sum(np.sin(2*pi*hz*rand(.993,1.008)*t+rand(0,5)) for hz in
              [2891,4360,5311,6317,7431,8258,9701,11478])
    y=(r+.024*rings)*np.exp(-t/decay)+.43*noise(t,3700,9500)*np.exp(-t/.009)
    play(hat,q,y*fade(t,.006),a*.235,pan)
def crash(q,a,pan):
    t=time(2.2)
    x=noise(t,2920,14300)*np.exp(-t*2.77)+.44*noise(t,6830,17800)*np.exp(-t*1.8)
    x+=.44*noise(t,610,9200)*np.exp(-t*21)
    play(hat,q,x*fade(t,.15),a*.36,pan,.001)

# Dispersive strings. Pluck position and magnetic pickup position impose
# different combs. Upper partials shed energy faster, particularly on mutes.
def string(note,d,voice,bend=0,mute=False,detune=0):
    t=time(d+.026)
    low=voice=='bass'
    solo=voice=='lead'
    pick=rand(.161,.219) if low else rand(.085,.152)
    pickup=rand(.181,.214) if solo else rand(.228,.288)
    vib=.048*np.sin(2*pi*rand(4.65,5.8)*t)*np.clip((t-.108)*4.5,0,1) if solo else 0
    slide=bend*np.exp(-t/.035)+(.048 if low else .054)*np.exp(-t*31)
    f=440*2**((note-69+detune+fuzz(.012))/12)
    ph=2*pi*np.cumsum((f/sr)*2**((vib+slide)/12))
    x=np.zeros_like(t)
    dispersion=rand(1,4)*1e-5
    decay=4.45 if mute else (1.30 if low else 1.72)
    for h in range(1,min(21 if low else 29,int(10100/f))):
        gain=np.sin(h*pi*pick)*np.sin(h*pi*pickup)/h**(1.61 if low else 1.12)
        damp=decay+(.65 if mute else .149)*h+.023*h*h
        x+=gain*np.sin(ph*(h*np.sqrt(1+dispersion*h*h))+fuzz(.076))*np.exp(-t*damp)
    x=norm(x)
    x+=noise(t,840,3840 if low else 8150)*np.exp(-t*157)*(.13 if low else .26)
    env=(1-np.exp(-t*(800 if low else 1720)))*fade(t,min(.062,d*.39))
    if mute: env*=np.exp(-8*t)
    return x*env
def bassline(q,n,l,a=.88,m=False):
    play(bass,q,string(n,l*.5,'bass',mute=m),.69*a,0,.0027)
def guitar(q,n,l,a=1,bend=0,ch=lead,p=0):
    play(ch,q,string(n,l*.5,'lead',bend=bend),a*.59,p,.0038)
def strum(q,notes,l,a,up=False,muted=False):
    for idx,pan in enumerate([-.78,.77]):
        chord=notes if idx==0 else notes[1:]+[notes[-2]+12]
        if up: chord=chord[::-1]
        delta=rand(.005,.008)
        for k,n in enumerate(chord):
            x=string(n,l*.5,'chord',mute=muted,detune=(-.032 if idx==0 else .039))
            put(rhythm,q*.5+idx*.009+k*delta+fuzz(.0025),x,a*rand(.117,.142),pan)

# Open A mixolydian riff, D-major release, dominant turn and a minor lift.
chords={'A':[45,52,57,61,64], 'G':[43,50,55,59,62], 'D':[50,57,62,66],
        'E':[40,47,52,56,62,64],'F':[42,49,54,57,61],'Z':[45,52,57,61,66,69]}
roots={'A':33,'G':31,'D':38,'E':28,'F':30,'Z':33}
changes='AGDEAGDEFD A EFD EAGDEZ'.replace(' ','')
assert len(changes)==20
for bar,key in enumerate(changes):
    b=bar*4
    roll=bar in (3,7,11,14,18)
    big=bar in (4,8,15)
    if bar==19:
        thump(b,1.13); crash(b,1.14,-.29); drum(b,116,.68,.31)
        bassline(b,33,3.32,1.06)
        strum(b,chords[key],3.55,1.23)
        guitar(b,69,3.32,.96,-.45); guitar(b+.026,76,3.19,.57,0,reply,.26)
        break
    if bar in (12,13,14):
        bassline(b,roots[key],1.11,.73)
        if bar<14:
            thump(b,.68); thump(b+2.5,.48); snap(b+2,.59,False)
            for j in range(4): metal(b+j,.45,.04)
            strum(b+1.5,chords[key],.32,.44,True,True)
            strum(b+3.5,chords[key],.28,.52,True,True)
        else:
            thump(b,.83); thump(b+1,.77); thump(b+2,.8)
            for i in range(7): snap(b+1+i*.25,.21+.073*i,False)
            drum(b+2.75,174,.83,-.54); drum(b+3,139,.9,0); drum(b+3.25,96,1,.55)
            strum(b,chords[key],2.34,.98)
        continue
    if bar==0 or big: crash(b,1.03,-.45 if bar%2 else .46)
    elif bar in (2,6,10,17): crash(b,.48,.34)
    for k in ([0,1.5,2,2.75] if bar%2==0 else [0,.75,1.5,2.5,3.5]):
        if k>2 and roll: continue
        thump(b+k,1 if k==0 else .88)
    snap(b+1,1.02)
    if not roll: snap(b+3,1)
    if bar in (1,5,9,16): snap(b+2.258,.28,False)
    for j in range(8):
        if roll and j>4: continue
        op=j==7 or (j==3 and bar in (2,6,9,16))
        metal(b+.5*j+.008*(j%2),.95 if j%2==0 else (.96 if op else .67),.154 if op else .046)
    if 4<=bar<=10 or bar>=15:
        for j in range(8):
            t=time(.115)
            play(hat,b+j*.5+.257,noise(t,7600,14200)*(1-np.exp(-t*133))*np.exp(-t*34)*fade(t),.105 if j%2 else .07,-.55)
    if roll:
        snap(b+2.5,.73,False); snap(b+2.75,.51,False)
        if bar==11:
            drum(b+3,142,.9,-.32); drum(b+3.25,97,1,.48)
        else:
            snap(b+3,.88); drum(b+3.25,148,.71,-.4); drum(b+3.5,111,.97,.32)
            if bar==18: thump(b+3.5,.87)
    n=roots[key]
    for loc,off,length,vol in [(0,0,.8,1),(.83,0,.12,.51),(1,7,.36,.81),(1.5,12,.43,.9),(2,0,.7,1),(2.75,7,.23,.68),(3,12,.43,.84),(3.5,7,.36,.81)]:
        if roll and loc>=3: continue
        bassline(b+loc,n+off,length,vol,length<.32)
    for loc,length,a,up,muted in [(0,.67,.98,False,False),(.75,.17,.52,True,True),(1,.25,.79,False,True),
                                  (1.5,.45,.94,True,False),(2.25,.2,.47,False,True),(2.5,.44,.89,True,False),
                                  (3,.28,.87,False,True),(3.5,.32,.74,True,False)]:
        if roll and loc>=2.5: continue
        strum(b+loc,chords[key],length,a*(.92 if bar<4 else 1.02),up,muted)
print('rhythm section ready',flush=True)

# Lead chart in quarter beats. The fourth argument is a chromatic scoop
# or a short downward release onto the written note.
riff=[
 [(0,69,.68,-.62),(.75,73,.23),(1,76,.43),(1.5,78,.68,-1.68),(2.25,76,.21),(2.5,73,.43),(3,69,.51),(3.75,66,.19)],
 [(0,67,.76,-.42),(1,71,.38),(1.5,74,.81,-.92),(2.5,71,.34),(3,69,.23),(3.25,67,.24),(3.5,64,.38)],
 [(0,66,.78,-1.73),(1,69,.36),(1.5,74,.64),(2.25,73,.2),(2.5,71,.44),(3,69,.73,-.28)],
 [(0,68,.43,-.68),(.5,71,.45),(1,76,1.14,-.5),(2.25,74,.18),(2.5,71,.43),(3.5,64,.18),(3.75,68,.19)]]
lift=[
 [(0,73,.77,-.46),(1,76,.37),(1.5,78,1.37,-1.91),(3,76,.44),(3.5,73,.45)],
 [(0,74,.79,-1.14),(1,73,.33),(1.5,69,.45),(2,66,.95),(3.25,69,.21),(3.5,74,.45)],
 [(0,76,.95,-1.36),(1,73,.38),(1.5,69,.41),(2,73,.4),(2.5,76,.41),(3,81,.82,-1.08)],
 [(0,80,.44,-1),(.5,76,.36),(1,74,.37),(1.5,71,.4),(2,68,.43),(2.5,64,.88,-.2)]]
end=[(0,68,.38,-.9),(.5,71,.35),(1,74,.38),(1.5,76,.63),(2.25,80,.22),(2.5,83,.31),(3,80,.46)]
for bar in [*range(12),15,16,17,18]:
    j=bar-15 if bar>=15 else bar%4
    chart=lift[j] if 8<=bar<=11 else riff[j]
    if bar==18: chart=end
    if bar==7: chart=chart[:-2]+[(3.5,68,.42,-1)]
    for at,n,d,*sl in chart:
        vol=rand(.91,1.06)*(.73 if d<=.24 else 1.01)
        bend=sl[0] if sl else 0
        guitar(4*bar+at,n,d,vol,bend,p=-.075)
        if bar>=15 or (bar>=4 and d>=.57):
            guitar(4*bar+at+.012,n-12,d*.98,vol*(.62 if bar>=15 else .37),bend*.57,reply,.32)
        if bar in (8,9,10,11) and d>.32:
            # Diatonic thirds under the high phrase.
            h={64:61,66:62,68:64,69:66,71:68,73:69,74:71,76:73,78:74,80:76,81:78}
            guitar(4*bar+at+.021,h[n],d*.89,vol*.39,bend*.49,reply,.45)

# A bright auxiliary guitar answers at the ends of phrases.
for bar,answer in [(1,[55,59,62]),(3,[59,62,64]),(5,[67,71,74]),(6,[57,62,66]),(7,[56,59,64]),
                   (9,[62,66,69]),(16,[67,71,74]),(17,[69,74,78])]:
    for k,n in enumerate(answer): guitar(bar*4+2.99+k*.25,n,.22,.49,-.1,reply,-.48)
# The sub-band plays a tacky little combo organ under the second half.
for bar,key in enumerate(changes):
    if bar<4 or bar in (12,13): continue
    for i,note in enumerate(chords[key][-3:]):
        d=1.38 if bar in [7,11,14,18] else 1.82
        t=time(d)
        hz=440*2**((note-69+rand(-.04,.04))/12)
        p=2*pi*hz*t+.14*np.sin(2*pi*5.83*t+i)
        z=(np.sin(p)+.39*np.sin(p*2)+.17*np.sin(p*3)+.25*np.sin(p*4))*.52
        z*=np.minimum(1,t/.073)*fade(t,.22)*(.75+.21*np.sin(2*pi*5.1*t+bar))
        play(glue,4*bar,z,.045 if bar<15 else .061,.48*(-1)**i)
print('guitar lines ready',flush=True)

def cabinet(x,drive,top):
    # Two broad cabinet resonances, edge breakup and a gently rolling top end.
    y=filt(x,89,9100)
    x=np.tanh(y*drive)/drive
    x=x+.53*filt(x,910,2640)+.23*filt(x,172,318)-.19*filt(x,430,675)
    return filt(x,108,top,3)
rhythm=cabinet(rhythm,4.2,4650)
lead=cabinet(lead,2.57,6110)
reply=cabinet(reply,2.72,5420)
bass=filt(.67*bass+.33*np.tanh(1.66*bass),35,2450)
# Dynamic control in stereo, and subtle bass ducking under the front of kicks.
def compress(x,knee=.18,ratio=3):
    power=uniform_filter1d(np.mean(x*x,axis=1),round(sr*.035))
    gain=(np.maximum(1,np.sqrt(np.maximum(power,0))/knee))**(1/ratio-1)
    return x*uniform_filter1d(gain,round(sr*.016))[:,None]
kick=filt(kick,31,6800)
kit=compress(filt(kit,88,12900),.156)
hat=filt(hat,535,15500)
bass=compress(bass,.223,2.8)
duck=np.minimum(1,uniform_filter1d(np.abs(kick[:,0]),round(sr*.064))*2.4)
bass*=1-.27*duck[:,None]
rhythm=compress(rhythm,.123)
lead=compress(lead,.175)
reply=compress(reply,.115)
def rms(x): return np.sqrt(np.mean(x**2))
for k in ['kick','kit','hat','bass','rhythm','lead','reply','glue']:
    x=globals()[k]
    print(k,'RMS %.3f peak %.3f'%(rms(x),abs(x).max()),flush=True)

def delay(x,d): return np.pad(x[:N-round(sr*d)],((round(sr*d),0),(0,0)))
def space(x,d,pre,low,high):
    # Short early reflections are followed by a diffuse, decaying stereo field.
    t=time(d)
    y=np.zeros_like(x)
    for j in range(2):
        ir=rng.normal(size=len(t))*np.exp(-t*6.48/d)*np.minimum(1,t/.021)
        ir/=np.linalg.norm(ir)
        for gap,w in [(.003,.27),(.012,.24),(.032,.18),(.041,.21),(.064,.14)]:
            ir[int(sr*(gap+rand(0,.004)))]+=w
        y[:,j]=s.oaconvolve(.84*x[:,j]+.16*x[:,1-j],ir)[:N]
    return filt(delay(y,pre),low,high)
# Delay panned towards the empty side of each answer.
slap=filt(.14*delay(lead[:,::-1],.101)+.15*delay(lead,.375)+.095*delay(reply,.246),390,3950)
slap[:,1]*=1.45
verb=space(lead+.43*rhythm+.74*reply,.97,.023,285,5750)
room=space(kit+.22*hat+.15*kick,.64,.008,190,7020)
print('room ready',flush=True)
# Six seconds of rewind. An actual reversed excerpt from the opening guitar
# bus, varispeed and filtered, is caught under the halftime dubs.
bed=lead+reply*.64+slap+rhythm*.53
tt=time(6)
cursor=sr*(8-1.1*tt+.035*tt**2+.035*np.sin(tt*2*pi))
back=np.column_stack([np.interp(cursor,np.arange(N),bed[:,c]) for c in range(2)])
back=filt(back,380,2870)
back*=np.minimum(1,tt/.18)[:,None]*fade(tt,.65)[:,None]
rewind=bus()
a=24*sr
rewind[a:a+len(tt)]=back
for k,n in enumerate([54,61,66,69,62,66,69,74,64,68,71,76]):
    when=48+k
    if k<9:
        x=string(n,.218,'lead',-.48)
        for d,v,p in [(0,.27,-.28),(.375,.146,.41),(.75,.076,-.62)]:
            put(rewind,when*.5+d,x,v,p)
for start,d,pan in [(7.6,.38,-.45),(14.94,1.04,.18),(23.45,.48,.51),(28.50,1.44,-.22),(37.6,.39,.42)]:
    t=time(d)
    sw=noise(t,1020,13470)*(t/d)**2.7*fade(t,.027)
    put(rewind,start,sw,.42,pan)
# Live room, lead and rhythm share a mild bus compressor. Preserve real
# headroom for engines and tire sounds in the trailer's final mix.
drums=kick*.88+kit*1.23+hat*1.48+room*.46
strings=lead*.87+reply*.88+rhythm*1.54+slap+verb*.39+glue*1.1
mix=drums+bass*.74+strings+rewind*.64
# Wind down the last note into the reverse edit, then let the band breathe
# before the downbeat at 30 seconds. Keep the two transients on the grid.
t=time(40)
cue=23.53
ix=round(sr*cue)
u=time(.46)
pos=ix+sr*(u-.97*u*u/(2*.46))
seg=mix[ix:ix+len(u)].copy()
motion=np.column_stack([np.interp(pos,np.arange(ix,ix+len(u)),seg[:,c]) for c in range(2)])
mix[ix:ix+len(u)]=motion*fade(u,.082)[:,None]
join=ix+len(u)
mix[join:join+240]*=np.linspace(0,1,240)[:,None]
drive=np.interp(t,[0,7.93,8,15.7,16,23.6,24,28,29.68,29.85,29.98,29.998,37.8,38,39.95],
                   [.89,.9,.98,.98,1.01,.99,.84,.84,.99,.16,.12,1.12,1.13,1.06,1.03])
mix*=drive[:,None]
# Widen the two rhythm takes without adding delay to the mono sum.
side=(mix[:,0]-mix[:,1])*.5
mix[:,0]+=.18*side
mix[:,1]-=.18*side
mix=filt(mix,29,18800)
mix=compress(mix,.285,2.08)
mix=filt(np.tanh(mix*.86),23)
# Stereo-linked look-ahead attenuation, no clipping or hard sample stops.
peaks=maximum_filter1d(np.max(abs(mix),axis=1),round(.046*sr))
gain=np.minimum(1,.731/np.maximum(peaks,1e-6))
mix*=uniform_filter1d(gain,round(.013*sr))[:,None]
mix*=.485/np.max(abs(mix))
mix[:100]*=np.linspace(0,1,100)[:,None]
mix[-sr//2:]*=np.cos(np.linspace(0,pi/2,sr//2))[:,None]**2
out = Path(sys.argv[1]) if len(sys.argv)>1 else Path('freestyle.wav')
dither=(rng.random((N,2))-rng.random((N,2)))/65536
pcm=np.round(32767*(mix+dither)).astype('<i2')
with wave.open(str(out),'wb') as f:
    f.setparams((2,2,sr,N,'NONE','not compressed'))
    f.writeframes(pcm.tobytes())
def db(x): return 20*np.log10(max(1e-9,x))
print('duration',N/sr,'peak %.2f dBFS'%db(abs(mix).max()),'RMS %.2f dBFS'%db(rms(mix)))
print('2-second section RMS', [round(float(db(rms(z))),1) for z in np.split(mix,20)])
print('L/R correlation %.3f'%np.corrcoef(mix.T)[0,1],flush=True)
