#!/usr/bin/env python3
"""Extract bare-earth measurements for the ten illustrated itinerary maps.

The baked asset stores signed-metre samples, not a picture of a map. Source
tiles are pinned by sha256 and need only be downloaded to regenerate. No
network access, geospatial SDK or download is needed by a build or the game.
"""
from pathlib import Path
import math, hashlib, struct, re, zlib, concurrent.futures, time, urllib.request, subprocess

here=Path(__file__).resolve().parent
root=here.parent.parent
cache=root/'.build'/'roadmap'/'elevation'
cache.mkdir(exist_ok=True,parents=True)
src=(root/'Platform'/'RoadTrips.swift').read_text().split('static let all: [RoadRegion] = [')[1].split('static let courses:')[0]
places=[tuple(map(float,a)) for a in re.findall(r'\.init\((-?[0-9.]+),([0-9.]+)\)',src)]
assert len(places)==40
width,height=240,155
base='https://s3.amazonaws.com/elevation-tiles-prod/terrarium/'
def tile(lon,lat,z):
    return ((lon+180)/360*2**z,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)*2**(z-1))
def frame(i):
    pts=places[i*4:i*4+4]
    xs,ys=zip(*pts)
    lon=(max(xs)+min(xs))/2; lat=(max(ys)+min(ys))/2
    east=math.cos(math.radians(lat))
    scale=min(432/max(.01,(max(xs)-min(xs))*east),303/max(.01,max(ys)-min(ys)))
    return lon,lat,377/scale/east,243/scale
frames=[frame(i) for i in range(10)]
keys=set(); zoom=[]
for lon,lat,dx,dy in frames:
    z=round(math.log2(360/(2*dx)*1.36)); zoom.append(z)
    a,b=tile(lon-dx,lat+dy,z); c,d=tile(lon+dx,lat-dy,z)
    keys.update((z,x,y) for x in range(int(a),int(c)+1) for y in range(int(b),int(d)+1))
print('raster pages',len(keys),zoom,flush=True)
source=here/'tiles.sha256'
existing={line.split()[1]:line.split()[0] for line in source.read_text().splitlines()} if source.exists() else {}
def fetch(key):
    z,x,y=key
    name=f'{z}/{x}/{y}.png'
    path=cache/name
    if not path.exists():
        path.parent.mkdir(parents=True,exist_ok=True)
        subprocess.run(['curl','--fail','--retry','2','--silent','--show-error','-L',base+name,'-o',str(path)],check=True)
    data=path.read_bytes()
    assert data[:8]==b'\x89PNG\r\n\x1a\n'
    digest=hashlib.sha256(data).hexdigest()
    if existing: assert existing[name]==digest, name
    return name,digest
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
    manifest=dict(pool.map(fetch,sorted(keys)))
source.write_text(''.join(f'{v}  {k}\n' for k,v in sorted(manifest.items())))
def decode(path):
    data=path.read_bytes(); i=8; compressed=b''
    while i<len(data):
        n=struct.unpack_from('>I',data,i)[0]; kind=data[i+4:i+8]; block=data[i+8:i+8+n]
        if kind==b'IHDR':
            assert block[:10]==struct.pack('>IIBB',256,256,8,2)
        if kind==b'IDAT': compressed+=block
        i+=12+n
    raw=zlib.decompress(compressed); out=bytearray(256*256*3)
    for y in range(256):
        k=y*769; o=y*768
        f=raw[k]
        for x in range(768):
            a=out[o+x-3] if x>=3 else 0
            b=out[o+x-768] if y>0 else 0
            if f==0: v=0
            elif f==1: v=a
            elif f==2: v=b
            elif f==3: v=(a+b)//2
            elif f==4:
                c=out[o+x-771] if x>=3 and y>0 else 0
                p=a+b-c; pa=abs(p-a); pb=abs(p-b); pc=abs(p-c)
                v=a if pa<=pb and pa<=pc else b if pb<=pc else c
            else: raise ValueError(f)
            out[o+x]=(raw[k+x+1]+v)&255
    return out
tiles={tuple(map(int,k[:-4].split('/'))):decode(cache/k) for k in manifest}
def ground(z,x,y):
    p=tiles[z,x//256,y//256]; i=((y%256)*256+x%256)*3
    return p[i]*256+p[i+1]+p[i+2]/256-32768
buf=bytearray(struct.pack('<4sHHHH',b'PBR1',width,height,len(frames),0))
for (lon,lat,dx,dy),z in zip(frames,zoom):
    buf+=struct.pack('<4d',lon,lat,dx,dy)
    for j in range(height):
        for i in range(width):
            u,v=tile(lon+dx*((i+.5)*2/width-1),lat+dy*(1-(j+.5)*2/height),z)
            x,y=int(u*256),int(v*256)
            buf+=struct.pack('<h',round(ground(z,x,y)))
dest=root/'Assets'/'RoadRelief.bin'; dest.parent.mkdir(parents=True,exist_ok=True)
dest.write_bytes(buf)
print(dest,len(buf),hashlib.sha256(buf).hexdigest())
