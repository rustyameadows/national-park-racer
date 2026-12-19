"""Pack real PARKBOUND race or Explore meshes. Fine pages replace only
their own terrain draws. The skyline, scenery and base ground stay resident.
"""
from pathlib import Path
from collections import defaultdict
import json
import math
import struct
import sys
import zlib

import numpy as np

from scene_data import Scene
from crowns import Crowns
from blocks import store, vertex, pin, save, bytes_on_disk

# Separate immutable rest transforms from the live poses written every frame.
# These are indices in each scene's own buffer. The kart pack has its own.
COINS=40
FINDER=48
DYNAMIC=COINS+FINDER
LIGHT_KINDS=(1,2,4,5,8,9,10)

def walkmap(code):
    def raw(name):
        b=Path('native/explore',code+'_'+name+'.dat').read_bytes()
        return zlib.decompress(b[4:])
    h=raw('field')
    x,z,n=struct.unpack_from('<iii',h,0)
    offset=12+5*5*8
    # Meter coordinates in the same orientation as Ground and Field in Godot.
    way=np.frombuffer(h,'u1',8*n*n,offset).reshape(2*n,2*n,2)
    d=offset+n*n*8
    water=np.frombuffer(h,'u1',n*n,d).reshape(n,n)
    paint=np.frombuffer(h,'u1',n*n,d+n*n*5).reshape(n,n)
    p=raw('path')
    count,length,width,datum,boards=struct.unpack_from('<ifffi',p)
    footway=np.frombuffer(p,'u1',2048**2,20+8*boards+20*count).reshape(2048,2048)
    # RG stores the original sub-metre path and road masks. B is actual water
    # coverage. A is the 1 m paint stripe mask. No reconstructed splines.
    field=np.empty((2*n,2*n,4),'u1')
    field[:,:,:2]=way
    field[:,:,2]=np.repeat(np.repeat(water,2,0),2,1)
    field[:,:,3]=np.repeat(np.repeat(paint,2,0),2,1)
    return {'extent':[x,z,n,width],'length':length,'size':n*2,
            'field':store(field.reshape(-1,4),predict=True), 'trail':store(footway.ravel())}

def sampled(obj,n,step,skirt):
    # Restore the one-cell skirts in the native adaptive terrain. Neighboring
    # tiles may switch LOD in either order and no collision shape is touched.
    q=np.arange(1 if skirt else 0,n-1 if skirt else n,step)
    q=np.union1d(q,[0,n-2,n-1] if skirt else [n-1])
    ids=(q[:,None]*n+q[None,:]).ravel()
    stride=len(q)
    r=np.arange(stride**2,dtype='i').reshape(stride,stride)[:-1,:-1].ravel()
    i=np.stack([r,r+1,r+stride,r+1,r+stride+1,r+stride],1).reshape(-1,3)
    return (*(a[ids] if a is not None else None for a in obj[:4]),i)

def bounds(t,points):
    lo=points.min(0);hi=points.max(0)
    centre=t[:,:,:3]@((lo+hi)*.5)+t[:,:,3]
    extent=np.abs(t[:,:,:3])@((hi-lo)*.5)
    lower=(centre-extent).min(0);upper=(centre+extent).max(0)
    return [round(float(e),4) for e in [*(lower+upper)*.5,*(upper-lower)*.5]]

class MeshPack:
    def __init__(self):
        self.vs=[];self.tri=[]
        self.cv=0;self.ci=0
    def add(self,v,tri):
        desc=[len(tri),self.ci,self.cv]
        self.vs.append(v);self.tri.append(tri)
        self.cv+=len(v);self.ci+=len(tri)
        return desc
    def files(self):
        return {'vb':store(np.concatenate(self.vs),predict=True),'ib':store(np.concatenate(self.tri),predict=True)}

def build(code):
    s=Scene(code)
    site=Path('bake')/code
    _,sx,sy,sz,x,z,size,lo,hi=map(float,(site/'bake.in').read_text().split())
    md={'version':3,'name':code,'sun':[sx,sy,sz],'map':[x,z,size,lo,hi-lo],**s.data['extra']}
    raw=np.memmap(site/'exposed.dat','u1','r')
    receivers=np.fromfile(site/'receivers.dat','<i4')
    cursor=0
    light=bytearray()
    regular=MeshPack()
    zones=defaultdict(lambda:[MeshPack(),[]])
    draws=[];finder=[];instances=[np.zeros((DYNAMIC,16),'f')]
    addresses=[np.zeros(DYNAMIC,'<i4')]
    cache={}
    crowns=Crowns()
    base=DYNAMIC
    proxy=s.name in ('JOTR','BRCA')
    for uid,r,t,ink,obj in s.iter():
        k=uid[2]
        dynamic=r['tag'] in ('lost','beacon')
        if dynamic:
            # Both the pickup and the return animations reuse the same meshes.
            finder.append([k,*regular.add(*vertex(obj,k))])
            continue
        nv=len(obj[0])
        starts=np.zeros(len(t),'<i4')
        if k in LIGHT_KINDS:
            lookup=receivers[cursor:cursor+len(t)]
            cursor+=len(t)
            if k==1 and len(t)==1:
                uv=np.ones((nv,2),'f')
                off=lookup[0]
                if off>=0:
                    lit=raw[off:off+nv]
                    uv[:,0]=(lit&15)/15.;uv[:,1]=(lit>>4)/15.
                obj=(*obj[:3],uv,obj[4])
        box=bounds(t,obj[0])
        entry=[base,len(t),*box,float(r['min']),float(r['max'])]
        zone=None
        n=math.isqrt(nv)
        if k==1 and n*n==nv and len(obj[4])==2*(n-1)**2:
            step=1
            if proxy:
                step=6 if n>160 else 4 if n>70 else 2 if n>40 else 1
            elif n>=35:
                step=8 if n>=180 else 4 if n>64 else 2
            if step>1:
                span=256 if proxy else 342
                zone=(int(math.floor(box[0]/span)),int(math.floor(box[2]/span)))
                mesh,items=zones[zone]
                items.append([k,*mesh.add(*vertex(obj,k)),*entry])
                obj=sampled(obj,n,step,not proxy)
        if uid not in cache:
            cache[uid]=regular.add(*vertex(obj,k))
        geom=cache[uid]
        if k in LIGHT_KINDS and k!=1:
            # The vertex shader adds the indexed vertex ID to this byte offset.
            for j,start in enumerate(lookup):
                if start>=0:
                    starts[j]=len(light)-geom[2]+1
                    if starts[j]==0:light.append(255);starts[j]=1
                    light.extend(raw[start:start+nv].tobytes())
        addresses.append(starts)
        marker='' if zone is None else str(zone[0])+'_'+str(zone[1])
        draws.append([k,*geom,*entry,marker])
        crowns.record(r,uid,draws[-1],t,starts)
        base+=len(t)
        instances.append(np.concatenate((t.reshape(-1,12),ink),axis=1).astype('f'))
    assert cursor==len(receivers),(cursor,len(receivers))
    if s.walk:
        md['visit']=walkmap(s.name)
        md['finder']=finder
        # Small moving details from Explore. Godot supplies only newly
        # entered cells and uses these same model indices for each pose.
        underfoot=[]
        for i,mesh in enumerate(md.pop('herbs')):
            assert len(s.data['meshes'][mesh]['groups'])==1
            k=7 if s.name=='JOTR' or i==6 else 9
            shade=i!=4 if k==9 else i!=0
            v,tri=vertex(s.mesh((mesh,0,k)),k)
            v[:,15]=127
            underfoot.append([*regular.add(v,tri),shade])
        md['underfoot']=underfoot
    else:
        draws.append([12,*regular.add(*pin()),0,COINS,0,0,0,0,0,0,0,0,''])
    # Shared irradiance field, unique per-instance sky and contact visibility.
    alternatives=crowns.pack(s,cache,light,bounds)
    if alternatives:
        md['crowns']=alternatives
    files=regular.files()
    files['objects']=store(np.concatenate(instances))
    files['light']=store(np.fromfile(site/'light.dat','u1').reshape(-1,4),predict=True)
    light.extend(bytes((-len(light))%4))
    files['exposure']=store(np.frombuffer(np.concatenate(addresses).tobytes()+light,dtype='<u4'))
    pages=[]
    for key,(pack,items) in zones.items():
        bounds_2d=np.asarray([a[6:12]for a in items])
        low=(bounds_2d[:,:3]-bounds_2d[:,3:]).min(0)
        high=(bounds_2d[:,:3]+bounds_2d[:,3:]).max(0)
        # Independent content IDs let equal grids share one downloaded index buffer.
        pages.append(dict(id=str(key[0])+'_'+str(key[1]),low=low.tolist(),high=high.tolist(),draws=items,files=pack.files()))
    md.update(draws=draws,instances=base,files=files,pages=pages)
    save(code,md)
    print(code,len(draws),'batches',len(pages),'detail pages',int(bytes_on_disk(files)/1e6),'MB core',
          int(sum(bytes_on_disk(p['files'])for p in pages)/1e6),'MB detail',flush=True)

if __name__=='__main__':
    for tag in sys.argv[1:]:build(tag)
