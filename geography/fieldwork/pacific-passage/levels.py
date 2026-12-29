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
from bridges import measured,AXIS
from heights import ground,sample,units
from paths import ZONE
from plan import connectors,survey,TRAIL
from transects import AXES

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

def deck_profiles(k,g):
    for label,q in measured().items():
        if AXIS[label]==k:
            d=sh.line_locate_point(g,sh.points(q[:,:2]))
            assert np.diff(d).min()>0
            yield label,d,q[:,2],q[:,3]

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
    isroad=k in AXES or k in ('gorge','lakeside','upper','middle','north','bay','bowman',
      'west','northBeach','northLot','picnic','cranberry','cook','cemetery','coupeville',
      'terry','hohRoad','hohCamp','hohLoop')
    if k=='dam':
        # Short ravine on the approach. Bare-earth posts dip 23 m
        # below the two adjacent road benches. Interpolate the bench
        # grade, not the bottom of the gully. No deck claim here.
        h+=smooth(214.,225.,s)*smooth(272.,256.,s)*(385.93-(s-225.)*.102-h)
    if k=='cross':
        # The DEM rides up onto SR 20 at the Discovery Trail underpass.
        # PSLC 2001 lower returns in the two 4 m cells next to the deck
        # give 49.20 and 49.40 m. Model a level path between the banks.
        h+=smooth(297,316,s)*(49.46-h)
    if k=='goose':
        h+=smooth(18.,1.,s)*(49.46-h)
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
    cap=dict(cascade=.105,strait=.095,landing=.14,engle=.137,beach=.163).get(k,.17 if isroad else .32)
    sigma=dict(cascade=7.,strait=6.,landing=4.7,engle=5.,beach=4.25).get(k,3.8 if isroad else 2.2)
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
        rec=np.loadtxt(TRAIL/'charts/OLYM-line.csv',delimiter=',',skiprows=1)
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
        # The beach entrance curves through a junction at the edge of the lake.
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
        if name=='beach':
            # Extend the highway's grade across the side road apron before
            # estimating the turn onto the steeper road to Cranberry Lake.
            main,vec,mz,mb,_=bed('strait')
            station=survey()['strait'].project(sh.Point(points[0]))
            slope=np.interp(station,main,np.gradient(mz,main))
            f=units(np.gradient(vec,axis=0))
            direction=np.array([np.interp(station,main,x)for x in f.T])
            grade=slope*direction+np.interp(station,main,mb)*direction[::-1]*[1,-1]
            plane=np.interp(station,main,mz)+(points-points[0])@grade
            z=z+smooth(19.,5.34,axis)*(plane-z)
        level[ix]=np.interp(along,axis,z)+side*np.interp(along,axis,bank)
        gap[ix]=d[use]
        length+=span
    assert gap.max()<4.0,(k,gap.max())
    return s,blur(bounded(level,s,.17),4,mode="nearest")
