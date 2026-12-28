"""Sections in metres, shared by the road study and production exporter.

Ground samples are never rewritten as bridges. Measure along each physical
arm first, then select arms in route order for a composite line. A nearest
road query alone would swap upper and lower levels at Arroyo Sequit.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur
from scipy.spatial import cKDTree
from alignment import LOOPS
from bridges import measured,PICKS
from heights import ground,sample
from paths import read,ZONE
from plan import connectors,survey,TRAIL
from transects import AXES

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

def deck_profiles(k,g):
    for label,q in measured().items():
        if PICKS[label][1]==k:
            d=sh.line_locate_point(g,sh.points(q[:,:2]))
            assert np.diff(d).min()>0
            yield label,d,q[:,2],q[:,3]
    if k=='bald':
        # The Prairie Creek span starts just before the DEM loses the bed.
        # Only the length comes from FHWA. Interpolate the two tied approaches.
        half=read('data/banks.json')['bridges']['04C0005']['structure_len_mt_049']/2
        yield 'prairie',np.array([32.-half,32.+half]),np.array([15.57,14.54]),np.zeros(2)
    if k=='approach':
        # 10TDL1472 returns have no bridge classification. The two
        # approaches and the bed below are measured. Retain headroom
        # above Bald Hills Road between the tied forest-floor heights.
        yield 'timber',np.array([30.,49.5]),np.array([403.22,403.65]),np.zeros(2)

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
    isroad=k in AXES or k in ('parking','bigRiver','groveLot','daylot','hurricane','sand','castle','albion','calpella','william','ukiah','kasten','ford')
    if k=='beach':
        # The filtered DEM includes bushes next to the crossing. Retain
        # the low bench under PCH and meet the surveyed curves on both sides.
        ref=np.array([[378,3.0],[390,2.30],[400,2.16],[410,2.08],[421,2.02],[433,2.09],[443,2.32]])
        w=smooth(373,391,s)*smooth(452,433,s)
        h+=w*(np.interp(s,*ref.T)-h)
    for label,d,z,b in deck_profiles(k,g):
        ext=10 if label in ('rocky','little','bixby') else 5
        hplan=np.interp(s,d,z)
        hplan+=np.minimum(0,s-d[0])*(z[1]-z[0])/(d[1]-d[0])
        hplan+=np.maximum(0,s-d[-1])*(z[-1]-z[-2])/(d[-1]-d[-2])
        w=smooth(d[0]-ext-3,d[0]-1,s)*smooth(d[-1]+ext+3,d[-1]+1,s)
        h+=w*(hplan-h)
        pad=32 if label in ('rocky','bixby','little') else 9
        bank+=np.interp(s,d,b)*smooth(d[0]-pad,d[0],s)*smooth(d[-1]+pad,d[-1],s)
        spans.append((float(d[0]),float(d[-1]),label))
    loop=k in LOOPS
    cap=dict(bald=.185,one=.115,snake=.13,pch=.085,heeser=.122,grove=.18,station=.325).get(k,.157 if isroad else .32)
    sigma=dict(one=8,pch=6,snake=5.25,beach=3.3,camp=2.9,grove=3).get(k,4 if isroad else 2.2)
    if loop:
        ext=min(130,len(s)-1)
        q=np.r_[s[-ext-1:-1]-s[-1],s[:-1],s[:ext]+s[-1]]
        h=blur(bounded(np.r_[h[-ext-1:-1],h[:-1],h[:ext]],q,cap),sigma*2)[ext:-ext]
        h=np.r_[h,h[0]]
    else:h=blur(bounded(h,s,cap),2*sigma,mode='nearest')
    # Keep the full physical deck level after grade filtering.
    for label,d,z,_ in deck_profiles(k,g):
        w=smooth(d[0]-5,d[0],s)*smooth(d[-1]+5,d[-1],s)
        ext=np.clip(s,d[0],d[-1])
        level=np.interp(s,d,z)+(s-ext)*np.interp(s,d,np.gradient(z,d))
        h+=w*(level-h)
    return s,p,h,bank,spans

@lru_cache(None)
def wheels(k):
    g=survey()[k]
    if k=='classic':
        rec=np.loadtxt(TRAIL/'charts/REDW-line.csv',delimiter=',',skiprows=1)
        d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(np.asarray(g.coords),axis=0),axis=1))]
        return d,np.r_[rec[:,3],rec[0,3]]
    if k in ZONE:
        s,p,h,bank,spans=bed(k)
        return s,h
    s,p,_=sample(g,.5)
    level=np.zeros_like(s);gap=np.full_like(s,np.inf)
    length=0
    for name,lo,hi in connectors(survey())[k]:
        axis,points,z,bank,spans=bed(name)
        span=abs((axis[-1] if hi is None else hi)-(axis[-1] if lo is None else lo))
        # Restrict assignment by *both* distance travelled and plan offset.
        # Disjoint arms are close in plan at the Coast Highway underpass.
        chunk=np.flatnonzero((s>length-36)&(s<length+span+36))
        d,i=cKDTree(points).query(p[chunk])
        use=d<gap[chunk]
        ix=chunk[use];j=i[use]
        level[ix]=z[j]
        gap[ix]=d[use]
        length+=span
    assert gap.max()<4.0,(k,gap.max())
    return s,blur(level,3)
