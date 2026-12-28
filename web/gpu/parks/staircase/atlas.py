"""Relief and road plans at desk, on the map, and in the park."""
import hashlib
import json
import struct
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, maximum_filter
from scipy.spatial import cKDTree
from country import PLAY, AREA, ROOT, smooth, xy, interp, distances, unit
from journeys import ROWS
from plan import classic as navajo
from cartography import line, tile
from assemble import relief

def paint(p,store):
    palette=[]
    shade=np.linspace(-1,1,16)[:,None]
    for j in range(16):
        if j<7:
            t=j/6
            base=(1-t)*np.array([181,88,55])+t*np.array([250,219,164])
        elif j<14:
            t=(j-7)/6
            base=(1-t)*np.array([215,194,132])+t*np.array([69,119,81])
        else:base=np.array([124,184,156]) if j==14 else np.array([65,144,155])
        palette.extend(np.clip(np.rint(base+shade*[53,51,40]+np.minimum(shade,0)*[17,8,-9]),0,255).astype('u1').ravel().tolist())
    def light(y):
        dz,dx=np.gradient(y,16)
        return np.tanh((.82*dx+.57*dz)*1.9)
    h=p.y[:-1,:-1]
    near=gaussian_filter(h,.8)
    broad=gaussian_filter(h,4.3)
    shadow=.56*light(near)+.78*light(broad)+.2*np.tanh((near-broad)*.08)
    green=gaussian_filter(p.basin.maps[:,:,0],3.2)
    foliage=gaussian_filter(p.basin.maps[:,:,3],1.8)
    iron=gaussian_filter(p.basin.maps[:,:,2],1.2)
    layers=4.56-3.7*iron+2.95*(p.basin.maps[:,:,1]-.53)
    layers=np.where(green>.147,6.68+4.77*green+2.78*foliage,layers)
    bands=np.clip(np.rint(layers),0,13).astype('u1')
    wet=p.kind[:-1,:-1]==80
    for rec in p.basin.flows.values():
        u,v=((rec[:,:2]-[p.x,p.z])//16).astype(int).T
        wet[v,u]=True
    wide=maximum_filter(wet,size=3)
    bands[wide]=14
    bands[wet]=15
    shadow[wide]=.09
    pixels=bands*16+np.rint(7.5+7.5*np.clip(shadow,-1,1)).astype('u1')
    return dict(step=16,palette=palette,indices=store(pixels.ravel()))

def chart(p,store):
    bounds=[p.x,p.z,p.X-p.x,p.Z-p.z]
    data=relief(*np.meshgrid(np.arange(p.x,p.X+1,128),np.arange(p.z,p.Z+1,128)),[p],p.far)
    names=[p.area.name]
    l,t,r,b=p.limit
    lines=[dict(kind=0,name=0,xy=[l,t,r,t,r,b,l,b,l,t])]
    for road in p.area.roads:
        if road.title not in names:names.append(road.title)
        kind=5 if road.through else 4 if road.material!=2 else 2
        step=9 if kind==5 else 4
        points=np.vstack([road.p[:-1:step],road.p[-1]])
        lines.append(dict(kind=kind,name=names.index(road.title),xy=np.round(points.ravel(),2).tolist()))
    return dict(version=1,utm=p.area.origin,bounds=bounds,coarse=128,camps=[],names=names,lines=lines,
                ridges=data,paper=paint(p,store),cells={})

def itinerary(shared,trip,store):
    common=dict(shared,names=list(shared['names']),lines=list(shared['lines']))
    if trip.race:
        road,a,b,_=trip.race
        s=np.linspace(0,road.axis[-1],round(road.axis[-1]/3)+1) if road.loop else np.linspace(a,b,round((b-a)/4)+1)
        points=road.pos(s)[:,[0,2]]
        if road.title not in common['names']:common['names'].append(road.title)
        common['lines'].append(dict(kind=6,name=common['names'].index(road.title),xy=np.round(points.ravel(),2).tolist()))
    else:
        v,_=classic()
        common['names'].append('Navajo Loop')
        common['lines'].append(dict(kind=6,name=len(common['names'])-1,xy=v[:,[1,3]].ravel().tolist()))
    guides=[]
    first=0
    for stop,g in trip.guides:
        guides.append(dict(stop=stop['i'],title=stop['name'],span=float(g[-1,2]),heading=stop['heading'],first=first,count=len(g)))
        first+=len(g)
    data=np.vstack([v for _,v in trip.guides])
    print(trip.code,first,'guide samples',len(trip.stops),'departures',len(trip.landmarks),'sights',
          len(common['lines']),'lines',flush=True)
    return dict(common,code=trip.code,stops=trip.stops,guides=guides,landmarks=trip.landmarks,
                sha256=hashlib.sha256(data.tobytes()).hexdigest()),store(data)

class Amphitheater:
    """Local desk detail follows the separate graded BRCA racing surface."""
    def __init__(self,p,road):
        self.plate=p
        self.area,self.kind,self.pitch=p.area,p.kind,p.pitch
        self.x,self.z,self.X,self.Z=p.bounds
        self.road=road
        self.index=cKDTree(road[:,[0,2]])
        # Render the measured loop in the AMPH frame, including
        # the original scale for bend and the shoulder cut in survey metres.
        f=np.roll(road[:,[0,2]],-1,axis=0)-np.roll(road[:,[0,2]],1,axis=0)
        self.right=unit(np.column_stack((-f[:,1],f[:,0])))
        a=np.arctan2(f[:,0],-f[:,1])
        turn=np.angle(np.exp(1j*(np.roll(a,-1)-np.roll(a,1))))
        k=turn/np.maximum(.001,1.9*np.linalg.norm(f,axis=1))
        k=gaussian_filter1d(k,2,mode='wrap')
        self.bank=.108*gaussian_filter1d(np.tanh(21*k),4,mode='wrap')

    def field(self,x,z):
        y=self.plate.field(x,z)
        gap,i=self.index.query(np.column_stack((x,z)),distance_upper_bound=10.26)
        sel=np.isfinite(gap)
        j=i[sel]
        d=gap[sel]
        across=self.right[j,0]*(x[sel]-self.road[j,0])+self.right[j,1]*(z[sel]-self.road[j,2])
        bed=self.road[j,1]-self.area.origin[2]-self.bank[j]*across-.14-.11*np.clip(d-3.4,0,2)
        y[sel]=bed+(y[sel]-bed)*smooth(4.4,10.26,d)
        return y

def classic():
    # Render a preview of the original lap in this UTM frame. It is not
    # an unlocked kart path in the free roam map.
    points,h=navajo()
    xz=xy('bry',points)
    p=np.c_[xz[:,0],h,xz[:,1]]
    road=p[:-1]
    s=distances(p[:,[0,2]])
    q=np.linspace(0,s[-1],1001)
    return np.round(np.column_stack((q,interp(q,s,p))),2),road

class WideRelief:
    """Keep narrow passes open on the shared regional sheet.

    A 32 m cell may contain both a river road and a cliff 90 m above
    it. Where a main road crosses, take the mean bed of the road samples
    as a ceiling on that cell. Leave the channels under bridges alone.
    Neither the local sheets nor either physics mesh use this reduction.
    """
    def __init__(self,p,pitch):
        self.plate=p
        self.area,self.kind,self.pitch=p.area,p.kind,p.pitch
        self.x,self.z,self.X,self.Z=p.bounds
        self.step=pitch

    def field(self,x,z):
        h=self.plate.field(x,z)
        # tile() passes the interior cell centres in row-major order.
        nx=round((self.X-self.x)/self.step)
        assert x.size==nx*round((self.Z-self.z)/self.step)
        for key in ('highway','burr','fold'):
            r=self.area.by[key]
            i,j=np.floor((r.p-[self.x,self.z])/self.step).astype(int).T
            k=(r.structure==0)&(i>=0)&(i<nx)&(j>=0)&(j<h.size//nx)
            cells,lookup,n=np.unique(j[k]*nx+i[k],return_inverse=True,return_counts=True)
            road=np.bincount(lookup,r.y[k])/n
            h[cells]=np.minimum(h[cells],road)
        return h

def studies(p,jobs,buf,data):
    # The high bit remains the wet mask on both sheets.
    wide=WideRelief(p,32) if p.area.zone=='ctr' else p
    whole=tile([wide],p.far,np.array(p.bounds[:2]),np.array(p.bounds[2:]),32,buf,None,8)
    for trip in jobs:
        key=trip.code
        if trip.race:
            stations=line(trip,ROWS[key])
            surface=p
        else:
            stations,road=classic()
            surface=Amphitheater(p,road)
        xz=stations[:,[1,3]]
        pad={'AMPH':193,'HOGB':706,'LCYN':759,'BURR':541}[key]
        pitch={'AMPH':1,'HOGB':3,'LCYN':3,'BURR':2}[key]
        section=tile([surface],p.far,xz.min(0)-pad,xz.max(0)+pad,pitch,buf,None,8)
        data[PLAY[key]]=dict(stations=stations.tolist(),route=section,whole=whole)
        print(trip.title,stations[-1,0],stations[:,2].min(),stations[:,2].max())

def write(data,buf,output):
    header=json.dumps(data,allow_nan=False,separators=(',',':')).encode()
    out=b'PBA1'+struct.pack('<I',len(header))+header+buf
    output.write_bytes(out)
    print(output,len(out),hashlib.sha256(out).hexdigest(),flush=True)
