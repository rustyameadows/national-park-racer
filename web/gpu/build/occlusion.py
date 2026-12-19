"""Trace sky visibility per expanded vertex. Instanced models retain unique lighting."""
from pathlib import Path
import os
import subprocess
import sys
import numpy as np
from scene_data import Scene
from native import PARKS, WALKS

def prepare(code):
    scene = Scene(code)
    place = Path('bake')/code
    _, sx, sy, sz, x, z, side, base, top = map(float,(place/'bake.in').read_text().split())
    cells=[]
    length=0
    with (place/'expose.bin').open('wb') as stream:
        for uid,rec,t,ink,(v,n,c,uv,idx) in scene.iter(True):
            k=uid[2]
            if k not in [1,2,4,5,8,9,10]:
                continue
            # Keep exactly the mesh coordinates of the terrain, stone and props.
            # The lighting fallback outside this footprint is the two-height atlas.
            verts=(v@t[:,:,:3].transpose(0,2,1)+t[:,None,:,3]).reshape(-1,3)
            dist=np.maximum(abs(verts[:,0]-x-side*.5),abs(verts[:,2]-z-side*.5))
            select=dist.reshape(len(t),len(v)).min(axis=1)<side*.5+32
            cells.extend(np.where(select,length+len(v)*(np.cumsum(select)-1),-1).tolist())
            if not np.any(select):continue
            take=np.repeat(select,len(v))
            post=np.empty((len(verts),7),'f')
            post[:,:3]=verts
            if k in (1,2) and n is not None:
                # Non-uniform rock scales require the inverse transpose.
                normal=(n@np.linalg.pinv(t[:,:,:3])).reshape(-1,3)
                normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-7)
                post[:,3:6]=normal
            else:
                post[:,3:6]=[0,1,0]
            w=np.clip((side*.5+32-dist)/80,0,1)
            post[:,6]=w if k in (1,2,5) else -w
            post[take].tofile(stream)
            length+=int(take.sum())
    np.array(cells,'<i4').tofile(place/'receivers.dat')
    print(code,length,'vertices,',len(cells),'instances',flush=True)
    return length

def build(code):
    place=Path('bake')/code
    count=prepare(code)
    subprocess.run(['../porosity','48' if code[:4] in PARKS[:3] else '24'],check=True,cwd=place)
    if (place/'exposed.dat').stat().st_size != count:
        raise ValueError('Incomplete visibility bake')
    (place/'expose.bin').unlink()

if __name__=='__main__':
    for code in sys.argv[1:]:build(code)
