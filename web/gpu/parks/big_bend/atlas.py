"""Parchment for the desk and Fieldbook, projected directly from the playing surface."""
import hashlib
import json
import struct
import numpy as np
import rasterio
from scipy.ndimage import gaussian_filter, maximum_filter, distance_transform_edt

from bend import FIELD, MAIN, PLAY, ORIGIN, OPTIONS, smooth
from journeys import ROWS
from cartography import line, tile
from assemble import relief

def paint(p,store):
    # A fixed palette keeps both the camera and the map aligned across
    # the four entries. Shade rock by its slope at two different scales.
    shade=np.linspace(-1,1,16)[:,None]
    table=[]
    for j in range(16):
        growth=j/13
        base=np.array([233,202,151])*(1-growth)+np.array([88,131,73])*growth
        if j>=14:base=np.array([78,155,159]) if j==14 else np.array([40,112,129])
        table.extend(np.clip(np.rint(base+shade*[51,45,39]+np.minimum(shade,0)*[18,7,-6]),0,255).astype('u1').ravel().tolist())
    def light(y):
        z,x=np.gradient(y,16)
        return np.tanh((.82*x+.57*z)*2.15)
    h=p.y[:-1,:-1]
    near=gaussian_filter(h,.8)
    broad=gaussian_filter(h,4.3)
    shadow=.56*light(near)+.78*light(broad)+.2*np.tanh((near-broad)*.08)
    # The paper map spans the full park. The higher-resolution local
    # cover used near roads has survey boundaries that would read as
    # straight edges at this scale. Use a single registered grid here.
    with rasterio.open(FIELD/'maps/greenness.tif') as src:
        e,n,_=ORIGIN
        expected=(e+p.x,n-p.Z,e+p.X,n-p.z)
        assert src.shape==h.shape and src.crs.to_epsg()==26913 and tuple(src.bounds)==expected
        measured=src.read(1)
    valid=measured!=255
    ndvi=(measured.astype('f')-127)/127
    growth=.54*smooth(-.052,.132,ndvi)+.46*smooth(.049,.296,ndvi)
    # Outside the US survey keep a subdued elevation tint. Feather
    # toward the survey over the last 400 m of covered ground.
    mix=smooth(0,25,distance_transform_edt(valid)).astype('f')
    vegetation=gaussian_filter(mix*growth+(1-mix)*(.07+.5*smooth(550,1040,h)),2.6)
    elevation=smooth(-48,1020,h)*.21
    bands=np.rint(13*np.clip(vegetation*.88+elevation,0,1)).astype('u1')
    wet=p.kind[:-1,:-1]==80
    wide=maximum_filter(wet,size=3)
    bands[wide]=14
    bands[wet]=15
    shadow[wide]=.09
    pixels=bands*16+np.rint(7.5+7.5*np.clip(shadow,-1,1)).astype('u1')
    return dict(step=16,palette=table,indices=store(pixels.ravel()))

def chart(p,store):
    bounds=[p.x,p.z,p.X-p.x,p.Z-p.z]
    data=relief(*np.meshgrid(np.arange(p.x,p.X+1,128),np.arange(p.z,p.Z+1,128)),[p],p.far)
    # Paper holds the entire field including the side roads and water.
    # Boundaries denote the simulated extent. Only lanes accept a cursor.
    names=['Big Bend']
    l,t,r,b=p.limit
    lines=[dict(kind=0,name=0,xy=[l,t,r,t,r,b,l,b,l,t])]
    for road in p.area.roads:
        if road.title not in names:names.append(road.title)
        kind=5 if road.name in MAIN or road.name=='old' else 4
        step=9 if kind==5 else 4
        points=np.vstack([road.p[:-1:step],road.p[-1]])
        lines.append(dict(kind=kind,name=names.index(road.title),xy=np.round(points.ravel(),2).tolist()))
    for code,options in OPTIONS.items():
        _,name,a,b=options[0]
        road=p.area.by[name]
        s=np.linspace(a,b,round((b-a)/4)+1)
        points=road.pos(s)[:,[0,2]]
        lines.append(dict(kind=6,name=names.index(road.title),xy=np.round(points.ravel(),2).tolist()))
    return dict(version=1,utm=ORIGIN,bounds=bounds,coarse=128,camps=[],names=names,lines=lines,
                ridges=data,paper=paint(p,store),cells={})

def itinerary(common,trip,store):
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

def studies(p,jobs,output):
    buf=bytearray()
    data={}
    whole=tile([p],p.far,np.array(p.bounds[:2]),np.array(p.bounds[2:]),32,buf,None)
    for trip in jobs:
        stations=line(trip,ROWS[trip.code])
        xz=stations[:,[1,3]]
        margin={'BOQU':1020,'CHIS':1310,'ROSS':1430,'ELEN':1270}[trip.code]
        section=tile([p],p.far,xz.min(0)-margin,xz.max(0)+margin,4,buf,None)
        data[PLAY[trip.code]]=dict(stations=stations.tolist(),route=section,whole=whole)
        print(trip.title,stations[-1,0],stations[:,2].min(),stations[:,2].max())
    header=json.dumps(data,allow_nan=False,separators=(',',':')).encode()
    out=b'PBT1'+struct.pack('<I',len(header))+header+buf
    output.write_bytes(out)
    print(output,len(out),hashlib.sha256(out).hexdigest(),flush=True)
