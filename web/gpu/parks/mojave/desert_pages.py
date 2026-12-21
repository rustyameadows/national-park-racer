"""Terrain and navigation catalogues for the Mojave and Death Valley.

Make the single metre wheel surface for the entire Explore polygon, on
both sides of the page seam and under every race. No separate race DEM.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse,json
import numpy as np
from shapely.geometry import box,shape
from shapely import transform
from pyproj import Transformer
from scipy.ndimage import gaussian_filter,uniform_filter
from rasterio.features import rasterize
from rasterio.transform import Affine
from desert_survey import FIELD, REGIONS, MATCH, BOUNDS, HALF, SCALE, Desert
from desert_rail import lines as rail_lines
from desert_lines import Itinerary, SUN, at, lengths, spans
from blocks import ROOT,store,save,bytes_on_disk
from pack import compress

SIDE=512
SKIRT=44
HEIGHT=SIDE+2*SKIRT+1

def sheets(ride):
    s=ride.s
    relief=s.map('bed')
    area=ride.extent.buffer(235.)
    locations=[(l,t)for t in range(s.top,s.bottom,SIDE)for l in range(s.left,s.right,SIDE)
               if area.intersects(box(l,t,l+SIDE,t+SIDE))]
    def draw(ij):
        i,(l,t)=ij
        x=l-SKIRT;z=t-SKIRT
        u=x-s.left;v=z-s.top
        y=relief[v:v+HEIGHT,u:u+HEIGHT]
        assert y.shape==(HEIGHT,HEIGHT)
        precision=24 if s.code=='AMBO' else 16
        row=np.rint(y*precision)
        assert row.min()>-32768 and row.max()<32767
        d=np.diff(row,axis=1,prepend=np.zeros((HEIGHT,1),'f4')).astype('<i2')
        # Signed zigzag small deltas put the runs of zeros into the
        # high plane. Keep the row anchor signed by decoding it too.
        data=((d<<1)^(d>>15)).astype('<u2')
        return dict(name='cut'+str(i),x=x,z=z,width=HEIGHT,height=HEIGHT,precision=precision,
                    step=1,skirt=SKIRT,zigzag=True,files=store(data.ravel()))
    with ThreadPoolExecutor(max_workers=4)as workers:grids=list(workers.map(draw,enumerate(locations)))
    print(s.code,len(grids),'one metre sheets, %.1f MB'%(bytes_on_disk({r['name']:r['files'] for r in grids})/1e6),flush=True)
    (s.folder/'sheets.json').write_text(json.dumps(grids,separators=(',',':')))
    return grids

def geo(s):
    points=np.arange(-14000,12001,2000)
    x,z=np.meshgrid(points,points)
    lon,lat=MATCH.transform(x+s.e,s.n-z)
    return dict(x=-14000,z=-14000,step=2000,stride=x.shape[1],lon=lon.ravel().round(8).tolist(),lat=lat.ravel().round(8).tolist())

def deposits(s):
    features=json.loads((FIELD/'landforms.geojson').read_text())['features']
    utm=Transformer.from_crs(4326,26911,always_xy=True)
    def local(lon,lat):
        e,n=utm.transform(lon,lat)
        return np.array(e)-s.e,s.n-np.array(n)
    for r in features:
        props=r['properties']
        if props.get('region')!=s.name or 'code'not in props:continue
        geom=shape(r['geometry'])
        yield transform(geom,local,interleaved=False),props['code']

def cover(s,forms,y,u,v,step):
    dz,dx=np.gradient(y/step)
    slope=np.hypot(dx,dz)
    sharp=np.clip((slope-.092)*2.1,0,1)
    brightness=170.;chroma=22.;patches=.16
    if step<128:
        i=(u+HALF)//4;j=(v+HALF)//4
        c=s.map('tone')[np.ix_(np.clip(j,0,HALF//2),np.clip(i,0,HALF//2))].astype('f4')
        red=c[:,:,0];nir=c[:,:,3]
        index=(nir-red)/(nir+red+1.)
        ok=(red>12)&(nir>4)&(abs(u[None])<=HALF)&(abs(v[:,None])<=HALF)
        brightness=np.where(ok,red,175.)
        chroma=np.where(ok,red-c[:,:,2],18.)
        detail=np.maximum(0.,gaussian_filter(red,1.38)-red)
        patches=np.where(ok,gaussian_filter(np.clip((index+.069)*5.7+detail*.022,0,1),.84),patches)
    mix=np.zeros_like(y,dtype='u1')
    if forms:
        affine=Affine(step,0,u[0]-.5*step,0,step,v[0]-.5*step)
        mix=rasterize([(p,2 if key.startswith('Qaed')else 1)for p,key in forms],
                      out_shape=y.shape,transform=affine,dtype='u1')
    # WorldCover channels are kept in the same slots as the original
    # parks. Habitat and exposed stone are independent shader inputs.
    if s.code=='AMBO':
        lava=np.maximum(np.clip((162-brightness)/62,0,1),.22+.54*sharp)*(mix>0)
        stone=np.maximum(sharp,lava)
        density=(.076+.673*patches)*(1.-stone*.93)
    elif s.code=='KELS':
        sand=(mix>0)*np.clip((brightness-170)/55,.10,1)
        stone=np.maximum(sharp*.67,.115)*(1.-.95*sand)
        density=(.202+.601*patches)*(1.-np.maximum(.94*sand,.78*stone))
    else:
        stone=np.clip(.83*sharp+.32*np.clip((y+56)/110,0,1),0,1)
        density=(.012+.133*patches)*(1.-stone*.88)*np.clip((y+82)/18.,0.,1.)
    tag=np.where(stone>.57,60,np.where(density>.44,20,30)).astype('u1')
    attr=np.rint(density*15).astype('u1')+(np.rint(stone*15).astype('u1')<<4)
    return tag,attr

def tiles(ride):
    s=ride.s
    x,z,w,h=BOUNDS
    forms=list(deposits(s))
    def slab(a,b,cols,rows,step):
        guard=12 if step<128 else 0
        u=np.arange(-guard,cols+guard)*step+a
        v=np.arange(-guard,rows+guard)*step+b
        y=s.grid(u,v,step)
        c,f=cover(s,forms,y,u,v,step)
        if guard:y,c,f=(q[guard:-guard,guard:-guard] for q in (y,c,f))
        return compress(y,c,None if step==128 else f[::2,::2] if step==8 else f)
    base=slab(x,z,w//128+1,h//128+1,128)
    def pages(step,distance):
        side=step*256
        keep=ride.extent.buffer(distance,join_style='mitre')
        left,top,right,bottom=keep.bounds
        cells={}
        for j in range(int((top-z)//side),int((bottom-z)//side)+1):
            for i in range(int((left-x)//side),int((right-x)//side)+1):
                a=x+i*side;b=z+j*side
                if not keep.intersects(box(a,b,a+side,b+side)):continue
                cells[str(i+j*(w//side))]=slab(a,b,257,257,step)
        return cells
    cells=pages(8,4150)
    horizon=pages(32,14200)
    print(s.code,'cells',len(cells),'horizon',len(horizon),'%.1f MB'%((bytes_on_disk(cells)+bytes_on_disk(horizon))/1e6),flush=True)
    f=dict(base=base,cells=cells,horizon=horizon)
    (s.folder/'region.json').write_text(json.dumps(f,separators=(',',':')))

def network(ride,stage,names):
    s=ride.s
    streams=[];beds=[];flares={}
    def encode(kind,name,p,h=None,half=0.):
        if name not in names:names.append(name)
        xy=np.rint(p*10).astype('<i4')
        assert np.all(np.any(np.diff(xy,axis=0)!=0,axis=1)),name
        d=np.diff(xy,axis=0,prepend=np.zeros((1,2),'<i4'))
        streams.append(np.vstack([[[kind,len(p)],[names.index(name),0]],d]).astype('<i4'))
        if h is not None:beds.append(h)
        if half>0:
            shift=round(half-{4:2.35,5:2.85,6:3.64}[kind],4)
            flares[name]=[[0,shift],[len(p)-1,shift]]
    encode(0,'',s.mask)
    if stage:
        for line in ride.race_lines():encode(line.kind,line.name,line.p,line.h,line.half)
    for line in ride.lines:
        # The stage has a separate width. Replace duplicate close survey
        # segments so the shoulder cannot steal the wheel plane at apex.
        if stage and line.name in ('Artists Drive','Crater Road','Crater Trail','Kelso Dunes Trail'):continue
        encode(line.kind,line.name,line.p,line.h,line.half)
    return store(np.vstack(streams)),store(np.concatenate(beds).astype('<f4')),flares

def pickup():
    # Extract the common mystery pin, including the animated material ID,
    # from a reviewed race. No resident course mesh goes into the stage.
    import sys
    sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
    from assetio import read_block,catalogue
    course=catalogue('ROMO')
    kind,count,first,offset,_,capacity,*_=next(item for item in course['draws']if item[0]==12)
    idx=np.frombuffer(read_block(course['files']['ib']),'<u4',count,first*4)
    vb=np.frombuffer(read_block(course['files']['vb']),'u1').reshape(-1,32)
    data=vb[offset:offset+int(idx.max())+1]
    return dict(vb=store(data),ib=store(idx)),[kind,count,0,0,0,capacity,0,0,0,0,0,0,0,0,'']

def courts(s):
    # Road marking, habitat clearance and tyre classification are made
    # from the same control rings. Scan-convert locally in the worker so
    # unrelated districts pay no memory cost for an apron.
    places=s.source('field-controls.json')
    if 'aprons' in places:areas=list(places['aprons'].values())
    else:areas=[q for q in places.values()if isinstance(q,dict)and 'outer_EN_m' in q]
    if s.code=='KELS':areas.append(dict(outer_EN_m=places['kelbakerJunction']['gravelMouth_EN_m']))
    result=[]
    for area in areas:
        for n,ring in enumerate([area['outer_EN_m'],*area.get('islands_EN_m',[])]):
            p=s.to_local(ring)
            result.append([247 if n else 248 if s.code=='KELS' else 249,*p.min(0).round(2),*p.max(0).round(2),
                          p.round(2).ravel().tolist()])
    return result

def publish(ride):
    s=ride.s;code=s.code;course=ride.course
    region=json.loads((s.folder/'region.json').read_text())
    names=[]
    lines,grades,flares=network(ride,False,names)
    race,deck,widths=network(ride,True,names)
    x,z=at(course.p,ride.start)
    dx,dz=at(course.p,ride.start+3)-[x,z]
    start=dict(x=x,z=z,heading=float(np.arctan2(dx,-dz)),name=course.name)
    gates=[]
    for m in (ride.start,ride.finish):
        forward=at(course.p,m+1.47)-at(course.p,m-1.47)
        gates.extend([*at(course.p,m),*np.round(forward/np.linalg.norm(forward),7)])
    files=dict(ridges=region['base'],lines=lines,grades=grades,race=race,deck=deck)
    meta=dict(version=2,code=code,sun=SUN[code],regionOnly=True,bounds=BOUNDS,utm=s.origin,epsg=26911,
        flares=flares,geo=geo(s),km2=round(s.meta['area_km2'],2),tile=2048,step=8,coarse=128,
        files=files,names=names,cells=region['cells'],bytes=bytes_on_disk(region['cells']),horizon=region['horizon'],
        start=start,gates=gates,widths=widths,roads=len(ride.widths),courts=courts(s),spans=spans(s),tracks=rail_lines(ride),scope=ride.scope,distance=round(ride.length,2))
    save(code+'-region',meta)
    # This journal is an open measure in metres. The GPU camera, the
    # stage and Explore use the same datum and cartographic frame.
    t=np.linspace(ride.start,ride.finish,int(np.ceil(ride.length/6.5))+1)
    x,z=at(course.p,t).T
    h=np.interp(t,course.d,course.h)
    samples=np.column_stack([x,h-s.h,z])
    reference=store((samples*SCALE).astype('<f4'),predict=True)
    for stage in [False,True]:
        name=code if stage else code+'-walk'
        buffers,pin=pickup() if stage else ({},None)
        save(name,dict(version=3,name=name,regionOnly=True,stage=stage,scale=SCALE,origin=s.h,sun=SUN[code],
            map=[-42,-42,84,-1090,1900],visit=dict(extent=[-100000,-100000,0,0]),openJournal=True,
            loopLength=float(ride.length),files=dict(journal=reference,**buffers),instances=112,pages=[],draws=[pin] if stage else [],finder=[]))
    if not (ROOT/(code+'-stands.json')).exists():save(code+'-stands',dict(version=1,code=code,sites=[],banks=None))

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('districts',nargs='*')
    parser.add_argument('--lines',action='store_true')
    args=parser.parse_args()
    for k in (args.districts or REGIONS):
        itinerary=Itinerary(Desert(k))
        if not args.lines:
            sheets(itinerary)
            tiles(itinerary)
        publish(itinerary)
