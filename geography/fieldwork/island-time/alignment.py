"""Station convention and fitted plan, shared by the survey and game exporter.

Every edit preserves the station on the *input*. Never use the fitted length
as an input station. See inspect_routes.py for both directions of each fit.
"""
from functools import lru_cache

import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from shapely.ops import substring

from landform import surface
from paths import axes, station

# Primary, other local races considered, and separate returns / side visits.
# Start and end for a circuit delimit one complete lap, with an independent grid.
OPTIONS = {
    'AKAK': [
        ('falls', 'Rainforest loop', 0, None, 'circuit', 3, 685),
        ('approach', 'The Honomū climb', 120, 5110, 'stage', 1, 120),
        ('approach', 'Field bends', 3040, 5110, 'stage', 1, 3040),
    ],
    'HILO': [
        ('garden', 'Liliʻuokalani Gardens', 0, None, 'circuit', 3, 958),
        ('outer', 'Waiākea Peninsula', 0, None, 'circuit', 2, 2030),
        ('peninsula', 'Banyan sprint', 100, 1720, 'stage', 1, 100),
    ],
    'HAVO': [
        ('rim', 'Crater Rim Drive', 240, 9040, 'stage', 1, 240),
        ('iki', 'Kīlauea Iki crossing', 0, None, 'circuit', 1, 3200),
        ('rim', 'Eastern forest', 5320, 9040, 'stage', 1, 5320),
    ],
    'COCR': [
        ('chain', 'Hōlei descent', 15000, 29620, 'stage', 1, 15000),
        ('chain', 'Through the craters', 175, 7280, 'stage', 1, 175),
        ('chain', 'Pali switchbacks', 17600, 24650, 'stage', 1, 17600),
    ],
}
VISITS = {'AKAK':['falls','approach','town','kalani'],
          'HILO':['garden','peninsula','pier','islet','gardenPath','red'],
          'HAVO':['rim','west','craterTrail','rimPath','rimApron','steam','vent','ikiRoad','iki','cone','devastation','cinder'],
          'COCR':['chain','puhimau','turnout','maunaulu','return','pali']}
CUT = {'chain':30100}
# Horizontal smoothing sigma (m). Stay below the spacing of parallel trails.
SMOOTH = {'falls':9., 'approach':10., 'garden':15., 'peninsula':13., 'outer':11.,
          'rim':16., 'chain':9., 'iki':3., 'red':2.5, 'islet':4., 'gardenPath':4.}
# Right of survey line, measured looking in increasing station. The shoulder
# drops into the sea on the west and into the pond under the north lobe.
GARDEN = [(0,0),(85,0),(130,4),(164,7),(225,6),(266,3),(300,2),(336,1),
          (378,-5),(414,-5.6),(447,-5.6),(475,-4),(505,-1),(541,0),(560,0),
          (600,3),(675,4),(755,3),(812,3),(853,4),(930,3.5),(1015,2),(1067,0)]
# The paved public footpath uses stairs. This is the kart shelf in metres,
# not a reconstruction of tread elevations. Near-stream DEM cells are below it.
SHELF = [(0,354),(42,351),(94,351.5),(146,346),(180,344.7),(222,342),
         (255,342.5),(308,346.6),(359,342),(412,340.5),(451,344),(495,348),
         (556,355.8),(584,355.4),(626,360.5),(675,359),(728,354.5),(735,354)]


@lru_cache
def raw():
    return axes()


def clip(name, start=0., end=None):
    r = raw()[name]
    return substring(r,start,min(end or r.length, CUT.get(name,r.length)))


def normalise(p):
    return p / np.maximum(np.linalg.norm(p,axis=-1,keepdims=True),1.e-10)


def direction(xy, loop):
    d = np.gradient(xy,axis=0)
    if loop:
        d[0] = d[-1] = xy[1]-xy[-2]
    return normalise(d)


def soften(p, span, loop):
    if loop:
        q = gaussian_filter1d(p[:-1],span,axis=0,mode='wrap')
        return np.concatenate([q,q[:1]])
    b = min(round(5*span),len(p)-1)
    padded = np.pad(p,[(b,b)]+[(0,0)]*(p.ndim-1),mode='reflect',reflect_type='odd')
    return gaussian_filter1d(padded,span,axis=0)[b:-b]


@lru_cache
def fitted(key):
    original = clip(key)
    s, p = station(original,.5)
    loop = original.is_ring
    if key == 'garden':
        right = direction(soften(p,16,True),True)[:,::-1]*[1,-1]
        p += right * np.interp(s,*np.array(GARDEN).T)[:,None]
    plan = soften(p,SMOOTH.get(key,4.)*2,loop)
    if key == 'iki':
        # Hairpins on the foot trail can approach 1.5 m radius. Round the
        # tightest bends about the local centre of curvature without moving
        # an entire switchback or connecting adjacent legs.
        from scipy.ndimage import minimum_filter1d
        for _ in range(3):
            v = np.diff(plan,axis=0)
            u = normalise(v)
            ds = np.linalg.norm((v[1:]+v[:-1])*.5,axis=1)
            r = ds / np.maximum(np.linalg.norm(np.diff(u,axis=0),axis=1),1.e-8)
            for j in 1+np.flatnonzero((r == minimum_filter1d(r,51)) & (r < 4)):
                ctr = plan[j]+r[j-1]*normalise(u[j]-u[j-1])
                indices = np.arange(j-43,j+44) % (len(s)-1)
                w = np.exp(-np.square(np.arange(-43,44)/16)) * min(.7,(4-r[j-1])*.7)
                plan[indices] += w[:,None]*normalise(plan[indices]-ctr)
            plan[-1] = plan[0]
    if loop:
        assert np.allclose(plan[0],plan[-1])
    return s, plan


def heights(code,key,s,p):
    if key == 'falls':
        return np.interp(s,*np.array(SHELF).T)
    h = surface(code,*p.T).astype(float)
    if key == 'garden':
        return np.maximum(1.72,h)
    if key == 'islet':
        # Estimated deck over the gap in the shoreline grid. End ramps on land.
        return np.interp(s,[0,10,44,75,100,140,183],[1.65,2.18,3.55,2.5,1.65,1.52,1.85])
    if key == 'red':
        return np.interp(s,[0,60,85,104,119,142,154,166,181,194],[1.65,1.67,1.21,1.5,1.25,1.56,2.94,1.5,1.14,1.35])
    if key == 'gardenPath':
        return np.maximum(h,1.39)
    return h


def samples(key,lo,hi):
    s,p = fitted(key)
    t = np.r_[float(lo),s[(s>lo)&(s<hi)],float(hi)]
    return t,np.stack([np.interp(t,s,v) for v in p.T],axis=1)
