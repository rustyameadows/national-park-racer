"""Sections in metres, shared by the road study and production exporter.

Use the creek floor under Owachomo. The crown has its own solid geometry.
"""
from functools import lru_cache
import numpy as np
from scipy.ndimage import gaussian_filter1d as blur
from alignment import LOOPS
from heights import ground,sample
from paths import ZONE
from plan import survey
from transects import AXES

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

def bounded(h,s,grade):
    d=s*grade
    def top(q):
        return np.maximum(np.maximum.accumulate(q+d)-d,np.maximum.accumulate((q-d)[::-1])[::-1]+d)
    return .5*(top(h)-top(-h))

@lru_cache(None)
def bed(k):
    g=survey()[k]
    s,p,t=sample(g,.5)
    h=ground(ZONE[k],p)
    bank=np.zeros_like(h)
    spans=[]
    isroad=k in AXES or k in ('ascent','neck','driveIn','driveOut','lotEast')
    if k=='under':
        from arches import floor
        h=floor('owachomo',p,h)
    loop=k in LOOPS
    cap=dict(ascent=.167,valley=.158,neck=.134,drive=.136,muley=.17,
             upper=.45,sipapu=.38,under=.44,kachina=.41).get(k,.145 if isroad else .40)
    sigma=dict(ascent=3.2,valley=3.8,neck=4.,drive=4.1,muley=3.7,high=6.2,bear=5.7,
               gate=5.,circle=2.5,upper=1.48,under=1.46).get(k,3.75 if isroad else 1.73)
    if loop:
        ext=min(130,len(s)-1)
        q=np.r_[s[-ext-1:-1]-s[-1],s[:-1],s[:ext]+s[-1]]
        h=blur(bounded(np.r_[h[-ext-1:-1],h[:-1],h[:ext]],q,cap),sigma*2)[ext:-ext]
        h=np.r_[h,h[0]]
    else:h=blur(bounded(h,s,cap),2*sigma,mode='nearest')
    return s,p,h,bank,spans

@lru_cache(None)
def wheels(k):
    s,p,h,bank,spans=bed(k)
    return s,h
