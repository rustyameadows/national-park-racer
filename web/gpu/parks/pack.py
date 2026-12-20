"""Compile public-domain transport and elevation data plus ESA land cover.
The live game uses the same local metres as the NPS trail art and the kart.
No terrain generator, live service or network token is required at play time.
"""
import json, os, sys
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'build'))
from basin import source,parks,local,layout,boundary,polygons,pages,grid
from blocks import store,save
from scene_data import Scene

UNIT=2048
STEP=8
def lines(feature):
    g=feature['geometry']
    if g['type']=='LineString': yield g['coordinates']
    elif g['type']=='MultiLineString':yield from g['coordinates']
    else:raise ValueError(g['type'])

def ways(key):
    # Road surface is a game material choice where transport data has no
    # surface field. These are map references, not vehicle access advice.
    if key=='YOSE':
        for item in source(key,'Roads'):
            p=item['properties']
            if p['RDCLASS'] in ('Private','Service') or p['RDSTATUS']!='Existing':continue
            kind=4 if p['RDSURFACE']!='Asphalt' else 6 if p['RDCLASS']=='Secondary' else 5
            yield item,kind,p['RDNAME']
    else:
        for item in source(key,'layer32'):
            p=item['properties']
            name=p['name'] or ''
            if any(t in name.lower() for t in ['service','maintenance','quarters','residence','fire station','water tank','dump station','staff','utility','private']):continue
            if p['source_originator']!='National Park Service':continue
            trunk={'Park','Park Blvd','Keys View','Pinto Basin','North Entrance Blvd','Cottonwood Springs','Hoh Road','Hurricane Ridge Road','Sol Duc Hot Springs Road','Lake Crescent Road','Mora Road'}
            track={'Lost Horse Mine','Lower Covington Flat','Covington Flat Rd','Desert Queen Mine','Queen Valley','Big Horn Pass','Stirrup Tank','Deer Park Road','Obstruction Point Road','Whiskey Bend Road','Staircase Road','Dosewallips Road'}
            yield item,6 if name in trunk else 4 if name in track else 5,{'Park':'Park Boulevard','Park Blvd':'Park Boulevard'}.get(name,name)
        if key=='OLYM':
            for item in source(key,'layer30'):
                if item['properties']['us_route']=='101':yield item,6,'US 101'
    if key=='JOTR':
        for item in source(key,'Trails'):
            p=item['properties']
            if p['TRLSTATUS']=='Existing' and p['PUBLICDISPLAY']=='Public Map Display':yield item,1,p['TRLNAME']
    else:
        for item in source(key,'layer37'):
            p=item['properties']
            if p['sourceoriginator']!='National Park Service':continue
            name=p['name'] or ''
            if name.isupper():name=name.title()
            yield item,1,name

def route_data(key):
    # Binary integer delta streams retain a decimetre grid, even across very
    # long trails. A separate name index lets the map label individual lines.
    parts=[];names=[''];extents=layout(key)
    x0,z0,w,h=extents
    def append(kind,name,a):
        xy=np.rint(a*10).astype('i')
        xy=xy[np.r_[True,np.any(np.diff(xy,axis=0)!=0,1)]]
        if len(xy)<2:return
        t=np.diff(xy,axis=0,prepend=np.zeros((1,2),'i'))
        if name not in names:names.append(name)
        parts.append(np.vstack([[[kind,len(t)],[names.index(name),0]],t]).astype('<i4'))
    for poly in boundary(key):
        for r in poly:append(0,'',r)
    for feature,kind,name in ways(key):
        for line in lines(feature):
            a=local(key,line)
            if np.any(a.min(0)>[x0+w,z0+h]) or np.any(a.max(0)<[x0,z0]):continue
            append(kind,name or '',a)
    print(key,'lines',Counter(int(p[0,0]) for p in parts),len(names),'labels',flush=True)
    return store(np.vstack(parts)),names

def dry_faces(cover,terrain):
    """Cull high-relief false water in optical shadows, before NHD.

    The cliff below Half Dome contains hundreds of such 8 m posts.
    Require both a slope on the post and a sustained grade across 64 m.
    Process strips so the large Pacific sector needs no list of ocean
    coordinates. Do not edit the source DEM or the shared survey cache.
    """
    changed=0
    for k in range(4,len(cover)-4,512):
        stop=min(len(cover)-4,k+512)
        j,i=np.where((cover[k:stop,4:-4]==80)&(terrain[k:stop,4:-4]>4.5))
        if not len(i):continue
        j+=k
        i+=4
        def rise(s):
            return np.hypot(terrain[j,i+s]-terrain[j,i-s],terrain[j+s,i]-terrain[j-s,i])
        cut=(rise(1)>6.4)&(rise(4)>31.)
        cover[j[cut],i[cut]]=60
        changed+=np.count_nonzero(cut)
    return changed

def classes(key):
    # Rasterize National Hydrography Database polygons at the same lattice
    # positions as the DEM. Respect islands. Retain ESA for the Pacific.
    source_map=np.load(f'field/{key}/classes.npy',mmap_mode='r')
    cover=source_map.copy()
    terrain=np.load(f'field/{key}/high.npy',mmap_mode='r')
    print(key,'steep shadow cells',dry_faces(cover,terrain),flush=True)
    if key=='JOTR':return cover
    x0,z0,_,_=layout(key)
    for layer in ('layer12','layer9'):
        for item in source(key,layer):
            kind=item['properties']['FTYPE']
            if kind not in (460,390,378):continue
            for p in polygons(item['geometry']):
                pts=[np.rint((local(key,points)-[x0,z0])/STEP).astype('i') for points in p]
                x,z=np.maximum(0,pts[0].min(0))
                x1,z1=np.minimum(cover.shape[::-1],pts[0].max(0)+1)
                if x1<=x or z1<=z:continue
                mask=Image.new('1',(x1-x,z1-z))
                pen=ImageDraw.Draw(mask)
                for j,r in enumerate(pts):
                    if len(r)>2:pen.polygon((r-[x,z]).ravel().tolist(),fill=int(j==0))
                cover[z:z1,x:x1][np.asarray(mask)]=70 if kind==378 else 80
    return cover

def compress(h,c,field=None):
    # Quantization is deliberately much finer than the source accuracy.
    q=np.rint((h+128.)*12.)
    if not np.isfinite(q).all() or q.max()>65535 or q.min()<0:raise ValueError((np.nanmin(h),np.nanmax(h)))
    q=q.astype('<u2')
    q[:,1:]=np.diff(q,axis=1)
    blend=np.empty((q.size,4 if field is not None else 3),'u1')
    blend[:,:2].view('<u2')[:,0]=q.ravel()
    blend[:,2]=c.ravel()
    if field is not None:
        if field.shape==h.shape:blend[:,3]=field.ravel()
        else:
            take=np.arange(257)//2
            blend[:,3]=field[np.ix_(take,take)].ravel()
    return store(blend)

def border(key):
    # Measure the hand-built level at its perimeter. This short transition
    # follows the existing mesh, including height adjustments for racing.
    s=Scene(key+'-walk')
    scale=s.data['extra']['scale']
    x,z,n,_=np.rint(s.data['extra']['bounds']).astype(int)
    p=np.arange(n+1)
    u=np.concatenate([p,p,p*0,p*0+n])+x
    v=np.concatenate([p*0,p*0+n,p,p])+z
    out=np.full(u.shape,np.nan,'f')
    for uid,record,t,ink,(a,*_) in s.iter(True):
        if uid[2]!=1:continue
        side=round(np.sqrt(len(a)))
        if side*side!=len(a):continue
        xyz=a.reshape(side,side,3)/scale
        if key!='JOTR':xyz=xyz[1:-1,1:-1]
        d=len(xyz)-1
        lo=np.rint(xyz[0,0,[0,2]]);hi=np.rint(xyz[-1,-1,[0,2]])
        if np.any(hi<=lo):continue
        m=(u>=lo[0])&(u<=hi[0])&(v>=lo[1])&(v<=hi[1])
        if not m.any():continue
        i=(u[m]-lo[0])*d/(hi[0]-lo[0]);j=(v[m]-lo[1])*d/(hi[1]-lo[1])
        a=i.astype(int).clip(0,d-1);b=j.astype(int).clip(0,d-1);f=i-a;g=j-b
        y=xyz[:,:,1]
        out[m]=np.where(f+g<=1.,y[b,a]*(1-f-g)+y[b,a+1]*f+y[b+1,a]*g,
            y[b+1,a+1]*(f+g-1)+y[b+1,a]*(1-f)+y[b,a+1]*(1-g))
    if not np.all(np.isfinite(out)):raise ValueError((key,'missing terrain edge samples',np.isnan(out).sum()))
    return store(out)

def horizon(key,terrain,c,stands,cm):
    """Intermediate land cover and relief, streamed in 8 km pages.
    A view may extend well beyond the park's drivable administrative ring.
    """
    rows,cols=cm.shape[0]//4,cm.shape[1]//4
    assert rows*4==cm.shape[0] and cols*4==cm.shape[1]
    # Keep a full page around every extended sample taken by the kart.
    disk=cm.reshape(rows,4,cols,4).any(axis=(1,3))
    fringe=np.pad(disk,1)
    include=np.logical_or.reduce([fringe[j:j+rows,i:i+cols]for j in range(3)for i in range(3)])
    def part(pair):
        j,i=map(int,pair)
        area=np.s_[j*1024:j*1024+1025:4,i*1024:i*1024+1025:4]
        zone=np.s_[j*512:j*512+513:2,i*512:i*512+513:2]
        return str(i+j*cols),compress(terrain[area],c[area],stands[zone])
    with ThreadPoolExecutor(4) as threads:items=dict(threads.map(part,np.argwhere(include)))
    print(key,'relief',len(items),'horizon blocks',flush=True)
    return items

def pacific(x,c):
    # Extract the western landfall from the same continuous cover mosaic.
    # Ignore small sea stacks for the bearing of swell. Their footprint
    # and collision still come from the original terrain and water layer.
    from scipy.ndimage import uniform_filter1d, median_filter, gaussian_filter1d
    shore=c[::4,:8192]
    land=((shore!=80)&(shore!=0)).astype('f4')
    filled=uniform_filter1d(land,19,axis=1,mode='nearest',origin=-9)
    line=(filled>.67).argmax(axis=1)
    # Refine using the nearest western water-to-land boundary.
    ix=np.arange(-2,17)
    nearby=land[np.arange(len(line))[:,None],np.clip(line[:,None]+ix,0,land.shape[1]-1)]
    line=x+8*(line+ix[(nearby>0).argmax(axis=1)])-4
    coast=gaussian_filter1d(median_filter(line.astype('f8'),5),1.14)
    return np.rint(coast).astype('i4').tolist()

def compile(key):
    x,z,w,h=layout(key)
    terrain=np.load(f'field/{key}/high.npy',mmap_mode='r')
    c=classes(key)
    stands=np.load(f'bake/stands-{key}.npy',mmap_mode='r')
    assert c.shape==terrain.shape==(h//8+1,w//8+1)
    cm=pages(key)
    roads,names=route_data(key)
    rim=border(key)
    base=compress(terrain[::16,::16],c[::16,::16])
    footprint=grid(key)
    scale=UNIT//STEP
    cells={}
    def tile(pair):
        j,i=map(int,pair)
        a=np.s_[j*scale:j*scale+scale+1,i*scale:i*scale+scale+1]
        b=np.s_[j*128:j*128+129,i*128:i*128+129]
        return str(i+j*cm.shape[1]),compress(terrain[a],c[a],stands[b])
    with ThreadPoolExecutor(6) as pool:cells.update(pool.map(tile,np.argwhere(cm)))
    total=sum(v['chunks'][0][4]for v in cells.values())
    manifest={'version':2,'code':key,'bounds':[x,z,w,h],'utm':list(parks[key][5:]),'epsg':parks[key][0],
              'km2':round(int(footprint.sum())*.001024),'tile':UNIT,'step':STEP,'coarse':128,
              'files':{'ridges':base,'lines':roads,'rim':rim},'names':names,'cells':cells,'bytes':total,
              'horizon':horizon(key,terrain,c,stands,cm)}
    if key=='OLYM':manifest['pacific']=pacific(x,c)
    if key=='JOTR':
        from skull.src.plots import markers
        manifest['jumbo']=markers()
    save(key+'-region',manifest)
    print(key,len(cells),'pages',round(total/1e6,2),'MB','base',sum(d['size'] for d in manifest['files'].values())//1000,'kB raw',flush=True)

if __name__=='__main__':
    for key in sys.argv[1:] or parks:compile(key)
