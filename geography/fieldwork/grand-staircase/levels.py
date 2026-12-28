"""Sections in metres, shared by the road study and production exporter.

Keep ground observations and the fictional racing surface separate. Only
the identified crossings bridge the gaps between the approach grades.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur
from alignment import LOOPS
from heights import ground,sample
from paths import ZONE
from bridges import profile
from plan import survey,classic
from transects import AXES

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

# Approach levels interpolated over the void left when bridge returns
# are removed from the bare-earth grid. Calf Creek has two parking lanes.
SPANS={'river':('highway',6143.,6187.),'wash':('burr',31420.,31436.),
       'walk':('cottonwood',15.,46.),'loop':('calf',586.,616.),'ford':('calf',190.,208.)}

def deck_profiles(k,g):
    for name,(axis,a,b) in SPANS.items():
        if axis!=k:continue
        d=np.array([a,b])
        if name in ('river','wash'):
            deck=profile(name,g,a,b)
            yield name,d,np.array(deck['endpoints']),np.full(2,deck['bank'])
            continue
        # Game estimates at two parking lanes and a shallow catenary
        # on the footbridge. The aerial gives the endpoints only.
        if name=='walk':
            d=np.linspace(a,b,17)
            z=np.linspace(1626.80,1627.65,17)-.44*np.sin(np.linspace(0,np.pi,17))
        elif name=='loop':z=np.array([1629.12,1628.29])
        elif name=='ford':z=np.array([1623.78,1623.48])
        else:raise KeyError(name)
        yield name,d,z,np.zeros_like(z)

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
    isroad=k in AXES or k.endswith('Lot') or k in ('camp','knoll','pullout','portal','turnout')
    if k=='singing':
        # Near-vertical, partly overhung walls. Ground returns go missing
        # inside the final chamber. Continue the floor as a shallow grade.
        u=np.array([56.,69.,80.,89.,101.,116.])
        v=np.array([1712.4,1712.8,1713.4,1714.1,1714.85,1715.6])
        f=smooth(53,67,s)
        h+=f*(np.interp(s,u,v)-h)
    for label,d,z,b in deck_profiles(k,g):
        ext=5
        hplan=np.interp(s,d,z)
        hplan+=np.minimum(0,s-d[0])*(z[1]-z[0])/(d[1]-d[0])
        hplan+=np.maximum(0,s-d[-1])*(z[-1]-z[-2])/(d[-1]-d[-2])
        w=smooth(d[0]-ext-3,d[0]-1,s)*smooth(d[-1]+ext+3,d[-1]+1,s)
        h+=w*(hplan-h)
        pad=12
        bank+=np.interp(s,d,b)*smooth(d[0]-pad,d[0],s)*smooth(d[-1]+pad,d[-1],s)
        spans.append((float(d[0]),float(d[-1]),label))
    loop=k in LOOPS
    cap=dict(highway=.133,burr=.135,fold=.178,upper=.182,calf=.137,notom=.157,
             navajo=.47,peek=.44,queens=.46,trail=.43,pool=.48,rim=.42).get(k,.148 if isroad else .4)
    sigma=dict(highway=6.5,burr=5.1,fold=3.9,calf=3.,notom=5.,upper=3.4,navajo=1.35,
               trail=1.5,peek=1.5,rim=1.65,queens=1.56).get(k,3.6 if isroad else 1.88)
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
    if k=='classic':
        p,z=classic()
        d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
        return d,z
    s,p,h,bank,spans=bed(k)
    return s,h
