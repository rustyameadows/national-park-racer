"""Measured Blue Ridge geometry in local east, height, south metres.

The survey axis survives smoothing. All gameplay positions, meshes and guides
use the final fitted ribbon. Geometry hashes are independent of project paths.
"""
import csv
from functools import lru_cache
import json
from pathlib import Path
import sys

import numpy as np
import rasterio
from rasterio.warp import reproject, Resampling
from rasterio.transform import from_origin
from scipy.ndimage import gaussian_filter1d, map_coordinates, distance_transform_edt
import shapely as sh

ROOT = Path(__file__).resolve().parents[4]
FIELD = ROOT/'geography/fieldwork/blue-ridge'
sys.path.insert(0,str(FIELD))
import measure


def read(name):
    return json.loads((FIELD/name).read_text())


def rows(name):
    with (FIELD/name).open() as file:
        return list(csv.DictReader(file))


# Areas in a district share an origin, even across separate visits.
# Plate boundaries are aligned on the 512 m horizon grid.
PARKS = {
    'SHEN': ('Skyline Drive', 'Shenandoah', (733000,4280000,800), ['ridge']),
    'ABBT': ('Peaks of Otter', 'Blue Ridge Parkway', (623400,4145300,760), ['peaks']),
    'LINN': ('Linn Cove', 'Blue Ridge Parkway', (427000,3995000,1250), ['linn']),
    'SMKY': ('Great Smoky Mountains', 'Tennessee', (269920,3952080,459), ['sugar','fork','cove']),
}
OPTIONS = read('options.json')
POINTS = {x['id']:x['properties'] for x in read('maps/explore.geojson')['features']}
GRIDS = read('terrain/grids.json')['grids']
GRIDS['grotto']=read('smokies/grotto.json')
SCENES = read('fieldbook.json')['visits']
SCALE = 1.62


def smooth(lo,hi,v):
    a=np.clip((v-lo)/(hi-lo),0.,1.)
    return a*a*(3.-2.*a)


def distances(xyz):
    return np.r_[0., np.cumsum(np.linalg.norm(np.diff(xyz,axis=0),axis=1))]


def interp(s,d,values):
    return np.stack([np.interp(s,d,f) for f in values.T],axis=-1)


def unit(v):
    return v / np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1.e-9)


def filt(a,sigma,loop=False):
    if loop:
        y=gaussian_filter1d(a[:-1],sigma,axis=0,mode='wrap')
        return np.concatenate((y,y[:1]))
    # Reflect with opposite polarity to preserve the end tangent.
    return gaussian_filter1d(np.pad(a,[(int(5*sigma),)*2]+[(0,0)]*(a.ndim-1),
                              mode='reflect',reflect_type='odd'),sigma,axis=0)[int(5*sigma):-int(5*sigma)]


@lru_cache
def axes():
    return measure.read_lines()[0]


@lru_cache
def grid(name):
    with rasterio.open(FIELD/'terrain'/(name+'.tif')) as ds:
        h=ds.read(1).astype('f')
    missing=h==-32768
    if missing.any():
        h[missing]=h[tuple(d[missing] for d in distance_transform_edt(missing,return_distances=False,return_indices=True))]
    return h*.1


DETAILS={'peaks':'abbott','sugar':'creek','fork':'grotto'}


def surface(name,e,n):
    def one(k):
        box=GRIDS[k]['bounds']
        step=GRIDS[k]['step_m']
        return map_coordinates(grid(k),[(box[3]-n)/step-.5,(e-box[0])/step-.5],order=1,mode='nearest')
    h=one(name)
    detail=DETAILS.get(name)
    if detail:
        x,y,X,Y=GRIDS[detail]['bounds']
        inside=(e>x)&(e<X)&(n>y)&(n<Y)
        if inside.any():
            edge=np.minimum(np.minimum(e-x,X-e),np.minimum(n-y,Y-n))
            h+=smooth(0,24,edge)*(one(detail)-h)
    return h


def panorama(code,cache):
    """Reproject the checked 1 arcsecond rasters to a 64 km static horizon."""
    from hashlib import sha256
    e,n,h=PARKS[code][2]
    # Centre the wide Smokies view between Cades Cove and the mountain roads.
    dx,dz=(-10240,4096) if code=='SMKY' else (0,0)
    x,z=dx-32768,dz-32768
    span=2049
    pixels=np.full((span,span),np.nan,'f')
    west,south,east,north=rasterio.warp.transform_bounds('EPSG:26917','EPSG:4326',
                        e+x,n-z-65536,e+x+65536,n-z,densify_pts=21)
    for key,spec in read('data/rasters.json')['horizon'].items():
        file=cache/'horizon'/(key+'.tif')
        with rasterio.open(file) as ds:
            bb=ds.bounds
            if east<bb.left or west>bb.right or north<bb.bottom or south>bb.top:
                continue
            assert sha256(file.read_bytes()).hexdigest()==spec['sha256'],key
            reproject(rasterio.band(ds,1),pixels,dst_transform=from_origin(e+x-16,n-z+16,32,32),
                      dst_crs='EPSG:26917',dst_nodata=np.nan,init_dest_nodata=False,
                      resampling=Resampling.bilinear,num_threads=3)
    lost=np.isnan(pixels)
    if lost.all(): raise ValueError('no regional relief for '+code)
    # Let the far unsurveyed edges fall below the atmospheric fade.
    if lost.any():
        dis,near=distance_transform_edt(lost,return_indices=True)
        pixels[lost]=pixels[tuple(q[lost] for q in near)]-np.minimum(2600,dis[lost]*4)
    pixels-=h
    return x,z,pixels


class Ribbon:
    """A road sampled every half metre. Axis is the original survey station."""
    def __init__(self,area,name,axis,coords,half,material,loop=False,sigma=5,heights=None):
        self.name,self.area,self.half,self.material,self.loop=name,area,half,material,loop
        self.spans=[]
        e0,n0,h0=area.origin
        axis=np.asarray(axis)
        if sigma>0: coords=filt(coords,sigma*2,loop)
        # Fit the deck centre between the two laser rail returns. The NBI
        # inventory pin is 166 m away and is never used as a coordinate.
        self.bank=np.zeros_like(axis,dtype=float)
        if name=='viaduct':
            fit=rows('deck/sections.csv')
            xs,es,ns,hs,banks=np.array([[float(v[k]) for k in ('axis_m','E_m','N_m','H_fit_m','bank_pct')] for v in fit]).T
            delta=interp(xs,axis,coords)
            w=smooth(12092,12125,axis)*smooth(12555,12520,axis)
            offset=filt(np.c_[es,ns]-delta,1.35)
            coords=coords+w[:,None]*interp(axis,xs,offset)
            self.bank=np.interp(axis,xs,banks*.01)*w
        p=(coords-[e0,n0])*[1,-1]
        if heights is None:
            h=surface(area.name,coords[:,0],coords[:,1]).astype(float)
        else: h=heights.copy()
        if name=='tunnel':
            v=rows('skyline/portal.csv')
            ties=[(float(r['source_s_m']),float(r['proposed_chord_h_m'])) for r in v if r['proposed_chord_h_m']]
            t,a=np.array(ties).T
            inside=(axis>=t[0])&(axis<=t[-1])
            h[inside]=np.interp(axis[inside],t,a)
            self.spans=[(9084,9278,'tunnel')]
        elif name=='viaduct':
            for row in rows('parkway/inventory.csv'):
                if row['source']!='BL' or row['axis']!='LNV': continue
                number=int(row['source_id'][4:7])
                if number in (176,177,178,179,180,183,99):
                    # Survey pins are feature labels. Centre the secondary
                    # decks over the low in the corresponding field window.
                    mid={176:9298,177:9601,178:10395,179:11179,180:11412,
                         183:13150,99:14268}[number]
                    length=float(row['length_m'])
                    self.spans.append((mid-length/2,mid+length/2,'concrete'))
            self.spans.append((12125,12520,'linn'))
        elif name=='lake':
            self.spans=[(270,301,'arch'),(1128,1184,'wood'),(1390,1495,'boardwalk')]
            h=np.maximum(h,760.37)
        elif name=='fork':
            self.spans=[(a+16,b-16,'wood') for a,b,_ in OPTIONS['fork']['structures']]
        elif name=='descent':
            self.spans=[(9428,9449,'concrete')]
        for start,end,kind in self.spans:
            if kind in ('tunnel','linn'): continue
            edge=(axis>=start)&(axis<=end)
            if not edge.any(): continue
            y1,y2=np.interp([start,end],axis,h)
            t=(axis[edge]-start)/(end-start)
            rise={'arch':.95,'concrete':.52,'wood':.26,'boardwalk':.06}[kind]
            h[edge]=y1*(1-t)+y2*t+4*rise*t*(1-t)
        # The bare-earth survey drops into stream beds where road
        # returns were removed. Limit grades in distance space, not by
        # clamping successive heights (which would move an entire summit).
        grade={'viaduct':.075,'descent':.099,'tunnel':.093,'lake':.125,
               'fork':.173,'fighting':.235,'cove':.15}.get(name,.18)
        along=distances(p)
        pad=min(len(p)-1,220) if loop else 0
        bounded=np.pad(h,(pad,pad),mode='wrap')
        distance=np.r_[along[-pad-1:-1]-along[-1],along,along[1:pad+1]+along[-1]] if loop else along
        d=distance*grade
        def major(a):
            return np.maximum(np.maximum.accumulate(a+d)-d,np.maximum.accumulate((a-d)[::-1])[::-1]+d)
        w={'viaduct':.93,'lake':.23,'descent':.54}.get(name,.5)
        h=(major(bounded)*w-major(-bounded)*(1-w))[pad:pad+len(p)]
        h=filt(h,{'lake':7,'fighting':6,'viaduct':23,'tunnel':18,'fork':17,'cove':13}.get(name,19),loop)
        if name=='viaduct':
            w=smooth(12100,12125,axis)*smooth(12543,12520,axis)
            extension=np.where(axis<xs[0],(axis-xs[0])*(hs[2]-hs[0])/10,
                               np.maximum(axis-xs[-1],0)*(hs[-1]-hs[-3])/10)
            h=h+w*(np.interp(axis,xs,hs)+extension-h)
        if name=='lake':
            h+=.52*(smooth(256,273,axis)*smooth(312,293,axis))
        self.p=p
        self.y=h-h0
        self.axis=axis
        self.forward=unit(np.gradient(p,axis=0))
        if loop:
            self.forward[0]=self.forward[-1]=unit(p[1]-p[-2])
        self.right=self.forward[:,::-1]*[-1,1]
        self.s=distances(p)
        self.length=self.s[-1]
        self.camber=np.zeros_like(self.bank)
        self.width=np.full(len(h),float(half))
        self.kind=np.full(len(h),material,int)
        self.structure=np.zeros(len(h),int)
        if name=='lake':
            self.kind[:]=2
            self.kind[axis<400]=1
        for start,end,kind in self.spans:
            match=(axis>=start)&(axis<=end)
            self.structure[match]=2 if kind=='tunnel' else 1
            if kind in ('boardwalk','arch','wood'): self.kind[match]=3
            if kind=='linn': self.width[match]=5.42
        self.title=name.title()
        area.roads.append(self)

    def pos(self,axis,side=0.,lift=0.):
        r=interp(axis,self.axis,self.right)
        xz=interp(axis,self.axis,self.p)+np.asarray(side)[...,None]*r
        height=np.interp(axis,self.axis,self.y)+side*np.interp(axis,self.axis,self.bank)+lift
        return np.stack((xz[...,0],height,xz[...,1]),axis=-1)

    def bearing(self,s):
        x,z=interp(s,self.axis,self.forward)
        return float(np.arctan2(x,-z))

    def between(self,a,b):
        s0,s1=np.interp((a,b),self.axis,self.s)
        s=np.linspace(s0,s1,max(3,round(abs(s1-s0)/.42)+1))
        xy=interp(s,self.s,self.p)
        d=distances(xy)
        speed=unit(np.gradient(xy,axis=0))
        bend=np.linalg.norm(speed[14:]-speed[:-14],axis=1)/5.88
        v=np.clip(np.sqrt(3.2/np.maximum(.001,np.pad(bend,7,mode='edge'))),4.,12.)
        v=np.minimum(v,3.0+.5*np.maximum(0,d[-1]-d))
        return np.c_[xy,d,v].astype('<f4')


def survey_road(area,name,key,start,end,half,material,sigma=5):
    path=axes()[key]
    stations=np.linspace(start,end,round((end-start)*2)+1)
    original=np.asarray(path.coords)
    xy=interp(stations,distances(original),original)
    return Ribbon(area,name,stations,xy,half,material,sigma=sigma)


def loop_road(area,name,half,material):
    if name=='lake':
        line=axes()['LAK']
        start=0.
        axis=np.linspace(start,line.length,round(line.length*2)+1)
        original=np.asarray(line.coords)
        coords=interp(axis,distances(original),original)
        return Ribbon(area,name,axis,coords,half,material,True,5.3)
    if name=='cove':
        axis,e,n,h=np.array([[float(r[k]) for k in ('axis_m','E_m','N_m','H_ground')] for r in rows('cove/ground.csv')]).T
    else:
        axis,e,n,h=np.array([[float(r[k]) for k in ('local_m','E','N','H_separate')] for r in rows('profiles/fighting.csv')]).T
    s=np.linspace(0.,axis[-1],round(2*axis[-1])+1)
    return Ribbon(area,name,s,interp(s,axis,np.c_[e,n]),half,material,True,
                  6.8 if name=='cove' else 2.4,np.interp(s,axis,h))


class Area:
    def __init__(self,code,name):
        self.code,self.name=code,name
        self.origin=PARKS[code][2]
        self.roads=[]
        if name=='ridge':
            self.main=survey_road(self,'tunnel','SKY',7830,27450,4.4,1,7.5)
        if name=='linn':
            self.main=survey_road(self,'viaduct','LNV',8070,14560,4.7,1,6.)
        if name=='peaks':
            self.main=loop_road(self,'lake',3.7,2)
            survey_road(self,'descent','PKY',5480,9900,3.6,1,7.)
        if name=='sugar': self.main=loop_road(self,'fighting',2.35,2)
        if name=='fork': self.main=survey_road(self,'fork','RFM',110,7960,3.2,1,4.5)
        if name=='cove': self.main=loop_road(self,'cove',3.05,1)

    def geo(self,x,z):
        return self.origin[0]+x,self.origin[1]-z
