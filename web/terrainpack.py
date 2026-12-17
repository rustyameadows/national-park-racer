"""Build complete browser geometry from PARKBOUND's original surveyed surfaces.

    python3 terrainpack.py [JOTR OLYM ...]   # run beside the staged dev/ folder
The output directory packed/ mirrors res://. Visit packs contain the entire
restored DEM, so a visitor never downloads the race's banked mesh too.
"""
import collections, json, struct, sys, zlib
from pathlib import Path
from meshcodec import MeshArchive,positions,surface
import numpy as np

EXP = ['JOTR','YOSE','OLYM']

def compressed(data):
    body = zlib.compress(data, 5)
    return struct.pack('<II',len(data),len(body)) + body

def put(name, data):
    f=dst/name
    f.parent.mkdir(exist_ok=True,parents=True)
    f.with_suffix('.part').write_bytes(data)
    f.with_suffix('.part').replace(f)
    print(name, round(len(data)*1e-6,3),'MB',flush=True)

def field(id):
    # Keep all half-metre collision cells losslessly in a sparse tile array.
    name='explore/'+id+'_field.dat'
    b=zlib.decompress((src/name).read_bytes()[4:])
    x,y,n=struct.unpack_from('<iii',b)
    out=bytearray(b[:212])
    p=212
    def section(k):
        nonlocal p
        part=b[p:p+n*n*k];p+=len(part)
        return np.frombuffer(part,np.uint8)
    tiles=section(8).reshape(n*2,n*2,2)
    sparse=tiles.reshape(n//16,32,n//16,32,2).transpose(0,2,1,3,4).reshape(-1,2048)
    taken=sparse.any(axis=1)
    offset=np.where(taken,(np.cumsum(taken)-1)*2048,-1).astype('<i4')
    out+=compressed(offset.tobytes())
    out+=compressed(sparse[taken].tobytes())
    # Preserve the desktop half-metre line work and its material channel.
    out+=compressed(tiles.tobytes())
    shore=section(1)
    cover=section(1)
    out+=compressed(shore.tobytes()) + compressed(cover.tobytes())
    out+=compressed(section(3).tobytes())+compressed(section(1).tobytes())
    streets=b[p:]; json.loads(streets)
    out+=compressed(streets)
    put(name,out)

def sections(b,i,n):
    a=np.frombuffer(b,'<f4',10*n,i)
    return (a[0:3*n].reshape(n,3),a[3*n:6*n].reshape(n,3),a[6*n:].reshape(n,4))

def restore(name):
    raw=zlib.decompress((src/name).read_bytes()[4:])
    n,length,width,datum,board=struct.unpack_from('<ifffi',raw)
    p=20+board*8
    route=np.frombuffer(raw,'<f4',3*n,p).reshape(n,3)[:,::2]
    p+=n*20+2048*2048
    header=compressed(raw[:p])
    replacements={}
    while p<len(raw):
        i,count=struct.unpack_from('<ii',raw,p);p+=8
        if count<0:
            replacements[i]=sections(raw,p,count*count)
            p+=40*count*count
        else:
            picks=np.frombuffer(raw,'<i4',count,p);p+=4*count
            patches=np.frombuffer(raw,'<f4',count*5,p).reshape(-1,5);p+=20*count
            replacements[i]=(picks,patches)
    return route,header,replacements

def terrain(name,local,replacements):
    b=(src/name).read_bytes()
    if not local:b=zlib.decompress(b[4:])
    p=0;i=0
    while p<len(b):
        if local:
            n,m=struct.unpack_from('<ii',b,p);p+=8
        else:
            n=m=35;p+=4
        at=p;p+=40*n*m
        key=i;i+=1
        if n!=m:continue # Joshua and Bryce use detached hems. Bake integrated hems.
        v,normal,c=sections(b,at,n*n)
        if key in replacements:
            r=replacements[key]
            if len(r)==3:
                v,normal,c=r
                n=round(len(v)**.5)
            else:
                rows,edits=r
                v=v.copy();normal=normal.copy();c=c.copy()
                v[rows,1]=edits[:,0]
                mix=normal[rows]+(edits[:,1:4]-normal[rows])*edits[:,4:5]
                normal[rows]=mix/np.linalg.norm(mix,axis=1,keepdims=True).clip(min=.001)
                c[rows,3 if local else 2]=1.
        clip=slice(None) if local else slice(1,-1)
        yield tuple(a.reshape(n,n,-1)[clip,clip] for a in (v,normal,c))

def grid(code,walk=False):
    local=code in ('JOTR','BRCA')
    scale={'JOTR':1.62,'BRCA':1.9}.get(code,1.65)
    folder=('' if code=='JOTR' else 'bryce/' if code=='BRCA' else 'atlas/'+code+'/')
    original=folder+('mesh.dat' if local else 'terrain.dat')
    name='explore/'+code+'_path.dat' if walk else original
    if walk:
        line,header,patches=restore(name)
        extent=zlib.decompressobj().decompress((src/('explore/'+code+'_field.dat')).read_bytes()[4:],12)
        ox,oz,extent=struct.unpack('<iii',extent)
        zone_origin=np.array([ox,oz])
        zones=[bytearray(struct.pack('<ii',0x504b5a31,i)) for i in range(16)]
    else:
        header=b''
        patches={}
    batches=collections.defaultdict(list)
    stride_counts=collections.Counter()
    count=0
    def sample(parts):
        nonlocal count
        v,normal,c=parts
        n=len(v)-1
        lo=np.round(v[0,0,::2]/scale)
        hi=np.round(v[-1,-1,::2]/scale)
        center=(lo+hi)*.5
        width=hi[0]-lo[0]
        # Keep every original survey sample. LOD switches on projected
        # error in the engine, independently of the network.
        pitch=width/n
        selector=np.clip(np.arange(-1,n+2),0,n)
        grids=[a[selector[:,None],selector[None,:]] for a in parts]
        # Keep coincident edges and hide seams with downturned skirts.
        low=np.ones(grids[0].shape[:2],bool);low[1:-1,1:-1]=False
        grids[0][:,:,1][low]-=scale*(.45+1.2*pitch)
        # The original positions, including every sub-metre sample around
        # the road and under the wheels, stay on their original float grid.
        # Channel data is packed to GPU color precision and snorm detail.
        for samples,factor in zip(grids[1:],[2048,255]):
            samples[:]=np.rint(samples*factor)/factor
            samples[samples==0]=0.0  # Normalize the sign bit only in shading attributes.
        k=len(selector)
        stride_counts[pitch]+=k*k
        count+=k*k
        radius=max(144,width*3)
        region=tuple(np.floor(center/radius).astype(int))
        zone=-1
        if walk and pitch<=8 and (hi>=zone_origin).all() and (lo<=zone_origin+extent).all():
            zx,zz=np.floor((center-zone_origin)*4/extent).astype(int).clip(0,3)
            zone=int(4*zz+zx)
        batches[(k,pitch,region,zone)].append(grids)
    for row in terrain(original,local,patches):
        sample(row)

    data=bytearray(header)
    # For a web build, GDScript index generation is unnecessarily costly.
    # Reuse one prefixable triangle list per group template and LOD.
    max_counts=collections.defaultdict(int)
    for (side,pitch,region,zone),tiles in batches.items():
        max_counts[side]=max(max_counts[side],min(max(1,22000//(side*side)),len(tiles)))
    data+=struct.pack('<i',len(max_counts)*(-2 if walk else 2))
    for side,size in sorted(max_counts.items()):
        for stride in [1,2]:
            u=np.r_[0,np.arange(1,side-2,stride),side-2,side-1]
            # The final extra strip is the narrow skirt. All LODs share bounds.
            coords=u[None,:]+side*u[:,None]
            a,b,c,d=coords[:-1,:-1],coords[:-1,1:],coords[1:,:-1],coords[1:,1:]
            idx=np.stack((a,b,c,b,d,c),axis=-1).ravel()
            arrays=(np.arange(size)[:,None]*side*side+idx).astype('<i4')
            data+=struct.pack('<iii',side,stride,len(idx))+compressed(arrays.tobytes())
    n_groups=0
    next_id=1
    geo=MeshArchive()
    if walk: sectors=[MeshArchive() for _ in zones]
    for (side,pitch,region,zone),tiles in sorted(batches.items()):
        maxsize=max(1,22000//(side*side))
        for at in range(0,len(tiles),maxsize):
            group=tiles[at:at+maxsize]
            # Vertices are available up front for accurate contact. Surface
            # attributes have separate frames for just-in-time GPU upload.
            data+=struct.pack('<IIf',side,len(group),scale*pitch)
            if walk:data+=struct.pack('<i',zone)
            xyz,normals,colors=(np.stack([item[idx] for item in group]) for idx in range(3))
            data+=geo.store(next_id,0,len(group),side,positions(xyz),xyz.tobytes())
            next_id+=1
            store=sectors[zone] if zone>=0 else geo
            record=store.store(next_id,1,len(group),side,surface(normals,colors,False),
                               normals.tobytes()+colors.tobytes())
            next_id+=1
            if zone>=0:
                # Keep exact surveyed geometry for every patch. Material and
                # slope details refine in place as the camera enters its area.
                zones[zone]+=record
                bands=[]
                for channel in (1,2):
                    a=np.stack([item[channel] for item in group])
                    # Smooth four-by-four sample footprints before reducing
                    # the precision of this distant fallback. Heights and
                    # driver contacts stay identical through refinement.
                    pad=(-side)%4
                    t=np.pad(a,((0,0),(0,pad),(0,pad),(0,0)),mode='edge')
                    n=(side+pad)//4
                    avg=t.reshape(len(group),n,4,n,4,-1).mean((2,4))
                    if channel==1:avg/=np.linalg.norm(avg,axis=3,keepdims=True).clip(min=.001)
                    coarse=np.repeat(np.repeat(np.rint(avg*8)/8,4,axis=1),4,axis=2)
                    coarse[coarse==0]=0.0
                    bands.append(coarse[:,:side,:side].astype('<f4'))
                data+=geo.store(next_id,2,len(group),side,surface(*bands,True),
                                bands[0].tobytes()+bands[1].tobytes())
                next_id+=1
            else:
                data+=record
            n_groups+=1
    print(name,'vertices',count,'batches',n_groups,'pitches',dict((str(float(k)),v) for k,v in stride_counts.items()),flush=True)
    geometry=dst.parent/'geometry'/(code+('walk' if walk else 'road')+'.bin')
    geo.write(geometry)
    print('surface',code,'walk' if walk else 'race',round(geometry.stat().st_size/1e6,3),'MB',flush=True)
    if walk:
        zone_dir=dst.parent/'zones'/code
        zone_dir.mkdir(parents=True,exist_ok=True)
        for i,b in enumerate(zones):
            assert len(b)>8
            sectors[i].write(zone_dir/(str(i)+'.bin'),b)
        print('zone MB',round(sum(p.stat().st_size for p in zone_dir.glob('*.bin'))/1e6,3),flush=True)
    put(name,data)

def main(root,parks,output=None):
    global src,dst
    src=Path(root).resolve()
    dst=Path(output) if output else Path('packed')
    standard=EXP+['BRCA']+sorted(f.parent.name for f in (src/'atlas').glob('*/terrain.dat') if f.parent.name not in EXP)
    for id in (parks or standard):
        if id in EXP:
            grid(id,True)
            field(id)
        grid(id)

if __name__=='__main__':
    main("dev",sys.argv[1:])
