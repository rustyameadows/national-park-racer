"""Relief and road plans at desk, on the map, and in the park."""
import hashlib
import json
import struct
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, maximum_filter
from scipy.spatial import cKDTree
from paths import PLAY
from country import AREA, ROOT, smooth, xy, interp, distances, unit
from journeys import ROWS
from pacific import SEA
from cartography import line, tile
from assemble import relief

def paint(p,store):
    # Shallow green water darkens through two depths. Sixteen relief
    # shades still separate the two sides of each narrow coastal valley.
    palette=[]
    shade=np.linspace(-1,1,16)[:,None]
    for j in range(16):
        if j<4:
            base=np.array([195,170,130])+j*np.array([16,14,8])
        elif j<14:
            t=(j-4)/9
            base=np.array([235,220,166])*(1-t)+np.array([76,139,110])*t
        else:base=np.array([121,194,181]) if j==14 else np.array([49,126,148])
        palette.extend(np.clip(np.rint(base+shade*[47,45,41]+np.minimum(shade,0)*[14,5,-7]),0,255).astype('u1').ravel().tolist())
    def light(y):
        dz,dx=np.gradient(y,16)
        return np.tanh((.82*dx+.57*dz)*1.9)
    h=p.y[:-1,:-1]
    near=gaussian_filter(h,.8)
    broad=gaussian_filter(h,4.3)
    shadow=.56*light(near)+.78*light(broad)+.2*np.tanh((near-broad)*.08)
    green=gaussian_filter(p.basin.maps[:,:,0],3.2)
    foliage=gaussian_filter(p.basin.maps[:,:,3],1.8)
    layers=4.4+5.8*green+2.45*foliage-1.6*smooth(21.,1.,h+p.area.origin[2])
    layers-=.9*(p.basin.maps[:,:,1]-.48)
    bands=np.clip(np.rint(layers),0,13).astype('u1')
    wet=p.kind[:-1,:-1]==80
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
    road,a,b,_=trip.race
    s=np.linspace(a,a+road.axis[-1],round(road.axis[-1]/3)+1)%road.axis[-1] if road.loop else np.linspace(a,b,round((b-a)/4)+1)
    points=road.pos(s)[:,[0,2]]
    if road.title not in common['names']:common['names'].append(road.title)
    common['lines'].append(dict(kind=6,name=common['names'].index(road.title),xy=np.round(points.ravel(),2).tolist()))
    guides=[]
    first=0
    for stop,g in trip.guides:
        guides.append(dict(stop=stop['i'],title=stop['name'],span=float(g[-1,2]),heading=stop['heading'],first=first,count=len(g)))
        first+=len(g)
    data=np.vstack([v for _,v in trip.guides])
    print(trip.code,first,'guide samples',len(trip.stops),'departures',len(trip.landmarks),'sights',
          len(common['lines']),'lines',flush=True)
    return dict(common,code=trip.code,stops=trip.stops,guides=guides,landmarks=trip.landmarks,landmarkTypes=trip.symbols,
                sha256=hashlib.sha256(data.tobytes()).hexdigest()),store(data)

def studies(p,jobs,buf,data):
    # The high bit remains the wet mask on both sheets.
    whole=tile([p],p.far,np.array(p.bounds[:2]),np.array(p.bounds[2:]),32,buf,None,8,sea_level=SEA if p.area.zone!='dia' else None)
    for trip in jobs:
        key=trip.code
        stations=line(trip,ROWS[key])
        surface=p
        xz=stations[:,[1,3]]
        pad=dict(DIAB=680,DECP=670,EBEY=514)[key]
        pitch=dict(DIAB=3,DECP=3,EBEY=2)[key]
        section=tile([surface],p.far,xz.min(0)-pad,xz.max(0)+pad,pitch,buf,None,8,sea_level=SEA if p.area.zone!='dia' else None)
        data[PLAY[key]]=dict(stations=stations.tolist(),route=section,whole=whole)
        print(trip.title,stations[-1,0],stations[:,2].min(),stations[:,2].max())

def write(data,buf,output):
    header=json.dumps(data,allow_nan=False,separators=(',',':')).encode()
    out=b'PBA1'+struct.pack('<I',len(header))+header+buf
    output.write_bytes(out)
    print(output,len(out),hashlib.sha256(out).hexdigest(),flush=True)
