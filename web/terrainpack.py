"""Build compact browser geometry from PARKBOUND's original surveyed surfaces.

    Called from build.py in the temporary build directory.
The output directory packed/ mirrors res://. Visit packs contain the entire
restored DEM, so a visitor never downloads the race's banked mesh too.
"""
import collections, json, struct, sys, zlib
from pathlib import Path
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
    # Visual coverage remains antialiased. Preserve road material at an edge.
    pix=tiles.reshape(n,2,n,2,2)
    way=np.empty((n,n,2),np.uint8)
    way[:,:,0]=((pix[:,:,:,:,0].sum((1,3),dtype=np.uint16)+2)//4)
    way[:,:,1]=pix[:,:,:,:,1].max((1,3))
    out+=compressed(way.tobytes())
    shore=section(1)
    cover=section(1)
    out+=compressed(shore.tobytes()) + compressed(cover.tobytes())
    # Relief paper is only a journal background. All overlays remain full accuracy.
    sheet=section(3).reshape(n//2,2,n//2,2,3)
    paper=((sheet.sum((1,3),dtype=np.uint16)+2)//4)
    paper=np.minimum(252,(paper+2)&252).astype(np.uint8)
    out+=compressed(paper.tobytes())+compressed(section(1).tobytes())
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

def grid(code,walk=False,lean=False):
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
        line=np.fromfile(src/folder/('trace.dat' if local else 'line.dat'),'<f4').reshape(-1,7)[:,[0,2]]
        header=b''
        patches={}
    line=line[::10 if walk else 4]/scale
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
        nearest=np.maximum(0,np.abs(line-center)-width*.5)
        distance=np.sqrt((nearest*nearest).sum(axis=1).min())
        # Subdivide very dense 96m visitor/race tiles before reducing the
        # survey grid, giving the swept road and visitor centreline preference.
        subdivide=(width>16 and distance<13) if compact else (local and width>24 and distance<28)
        if subdivide and width/n<=1.0:
            m=n//2
            for y in (0,m):
                for x in (0,m):
                    sample(tuple(a[y:y+m+1,x:x+m+1] for a in parts))
            return
        if compact:
            if distance < 6:desired=1
            elif distance < 21:desired=2
            elif distance < 65:desired=4
            elif distance < 150:desired=8
            elif distance < 384:desired=12 if local else 16
            else:desired=width/(4 if local else 8)
            if not local and code in ("YOSE","ROMO","MORA","LAVO") and width>=256 and distance<4500:desired=width/16
            if lean and not local and width>=256:desired=width/8
            if lean and 11<distance<384:desired*=1.6
            skip=max(i for i in range(1,n//4+1) if n%i==0 and (i==1 or width*i<=desired*n))
        else:
            if distance < (9 if walk else 12):
                desired=(1 if walk else .5)
            elif distance < 49: desired=2
            elif distance < 130:desired=3 if local else 4
            elif distance < 550:desired=4 if walk else 7
            elif distance < 1350:desired=6 if walk else 11
            elif distance < 4600:desired=18
            else:desired=60
            if lean and distance>12:desired*=1.5
            if not local and width>=512:desired=max(desired,width/16)
            if not local and width>=2048:desired=max(desired,width/8)
            skip=max(i for i in range(1,n//(6 if local else 8)+1) if n%i==0 and (i==1 or width*i<=desired*n))
        pitch=width*skip/n
        selector=np.clip(np.arange(-1,n//skip+2)*skip,0,n)
        grids=[a[selector[:,None],selector[None,:]] for a in parts]
        # Keep coincident edges and hide seams with downturned skirts.
        low=np.ones(grids[0].shape[:2],bool);low[1:-1,1:-1]=False
        grids[0][:,:,1][low]-=scale*(.45+1.2*pitch)
        # Quantize each band at an exact power of two, keeping finer
        # coordinates around the visitor route and live race contacts.
        if compact:
            detail=[64 if distance<28 else 8,32 if distance<28 else 8,16]
        else:
            detail=[64 if distance<100 else 16,32 if distance<180 else 16,32]
        for samples,factor in zip(grids,detail):
            samples[:]=np.rint(samples*factor)/factor
        k=len(selector)
        stride_counts[pitch]+=k*k
        count+=k*k
        radius=max(224 if compact else 144,width*4)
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
    total=0
    for (side,pitch,region,zone),tiles in sorted(batches.items()):
        maxsize=max(1,22000//(side*side))
        for at in range(0,len(tiles),maxsize):
            group=tiles[at:at+maxsize]
            # Vertices are available up front for accurate contact. Surface
            # attributes have separate frames for just-in-time GPU upload.
            data+=struct.pack('<IIf',side,len(group),scale*pitch)
            parts=[b''.join(a[i].astype('<f4',copy=False).tobytes() for a in group) for i in range(3)]
            if walk:data+=struct.pack('<i',zone)
            data+=compressed(parts[0])
            raw=compressed(parts[1]+parts[2])
            total+=len(raw)
            if zone>=0:
                # Keep exact surveyed geometry for every patch. Material and
                # slope details refine in place as the camera enters its area.
                zones[zone]+=raw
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
                    bands.append(coarse[:,:side,:side].astype('<f4').tobytes())
                data+=compressed(bands[0]+bands[1])
            else:
                data+=raw
            n_groups+=1
    print(name,'vertices',count,'batches',n_groups,'pitches',dict((str(float(k)),v) for k,v in stride_counts.items()),flush=True)
    # Accounting for the detailed layer too avoids overbuilding the base.
    cost=len(data)+(sum(len(b) for b in zones)*.84 if walk else 0)
    if cost>(1.49e6 if compact else 4.3e6) and not lean:
        print('second pass',flush=True)
        return grid(code,walk,True)
    if walk:
        zone_dir=dst.parent/'zones'/code
        zone_dir.mkdir(parents=True,exist_ok=True)
        for i,b in enumerate(zones):
            assert len(b)>8
            (zone_dir/(str(i)+'.bin')).write_bytes(b)
        print('zone sizes',[len(b) for b in zones],flush=True)
    put(name,data)

def main(root,parks,small=False,output=None):
    global src,dst,compact
    src=Path(root).resolve()
    compact=small
    dst=Path(output) if output else Path(__file__).resolve().parent/('compact' if compact else 'packed')
    standard=EXP+['BRCA']+sorted(f.parent.name for f in (src/'atlas').glob('*/terrain.dat') if f.parent.name not in EXP)
    for id in (parks or standard):
        if id in EXP and not compact:
            grid(id,True)
            field(id)
        grid(id)

if __name__ == "__main__":
    main("dev", EXP, output="packed")
    main("dev", [], small=True, output="compact")
