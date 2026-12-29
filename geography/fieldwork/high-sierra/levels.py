"""Sections in metres, shared by the road study and production exporter.

Ground samples are never rewritten as bridges. Measure along each physical
arm first, then select arms in route order for a composite line. Never use a height from a parallel road or the water below a deck.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur
from scipy.spatial import cKDTree
from alignment import LOOPS
from bridges import spans as crossings
from walkways import walks
from heights import ground,sample,units
from paths import ZONE
from plan import connectors,survey,TRAIL
from transects import AXES

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

def deck_profiles(k,g):
    if k in walks():
        item=walks()[k]
        axis=np.linspace(*item['bounds'],6)
        yield 'walk-'+k,axis,np.linspace(*item['endLevels_m'],6),np.zeros_like(axis)
    for name,b in crossings().items():
        if b['key']==k:
            axis=np.linspace(*b['bounds'],6)
            yield name,axis,np.linspace(*b['endLevels_m'],6),np.zeros_like(axis)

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
    isroad=k in AXES or k in ('museumLoop','roadsLoop','turnaround','sentinel','sentinelLoop',
        'swale','swaleLoop','stone','eastLake','lakeside','parking','campWest','campLoop','campEast',
        'shermanParking')
    for label,d,z,b in deck_profiles(k,g):
        ext=12
        hplan=np.interp(s,d,z)
        hplan+=np.minimum(0,s-d[0])*(z[1]-z[0])/(d[1]-d[0])
        hplan+=np.maximum(0,s-d[-1])*(z[-1]-z[-2])/(d[-1]-d[-2])
        w=smooth(d[0]-ext-3,d[0]-1,s)*smooth(d[-1]+ext+3,d[-1]+1,s)
        h+=w*(hplan-h)
        pad=14
        bank+=np.interp(s,d,b)*smooth(d[0]-pad,d[0],s)*smooth(d[-1]+pad,d[-1],s)
        spans.append((float(d[0]),float(d[-1]),label))
    loop=k in LOOPS
    cap={'climb':.133,'grade':.149,'canyon':.115,'pass':.117,'generals':.116,'summit':.86}.get(k,.164 if isroad else .54)
    sigma={'climb':4.6,'canyon':6.,'pass':6.,'generals':5.,'front':4.,'grove':3.9,'fork':2.45,'summit':1.05}.get(k,3.8 if isroad else 1.65)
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
        rec=np.loadtxt(TRAIL/'charts/YOSE-line.csv',delimiter=',',skiprows=1)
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
        # The two lines around Tunnel Log split briefly, then rejoin.
        chunk=np.flatnonzero((s>length-36)&(s<length+span+36))
        d,i=cKDTree(points).query(p[chunk])
        use=d<gap[chunk]
        ix=chunk[use];j=i[use]
        # Project to the tangent at the closest sample. Nearest-sample
        # heights alone would step by up to 4 cm on the steepest roads.
        tangent=units(np.gradient(points,axis=0))[j]
        delta=p[ix]-points[j]
        along=axis[j]+np.sum(delta*tangent,axis=1)
        side=np.sum(delta*tangent[:,::-1]*[1,-1],axis=1)
        level[ix]=np.interp(along,axis,z)+side*np.interp(along,axis,bank)
        gap[ix]=d[use]
        length+=span
    assert gap.max()<4.0,(k,gap.max())
    return s,blur(bounded(level,s,.17),4,mode="nearest")
