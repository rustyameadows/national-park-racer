"""Periodic rock fracture field for dimensional, cut stone in mountain views.
R is surface height, G is fracture depth and B is the variation in mineral
concentration across the split. Neutral data, no lighting or cast shadows.
"""
import numpy as np
from pathlib import Path
import zlib
import struct

rng = np.random.default_rng(1996)
size = 768
y,x = np.mgrid[0:size,0:size].astype('f')/size


def noise(n):
    grid = rng.uniform(-1,1,(n,n)).astype('f')
    a,b = np.floor(n*x).astype('i'),np.floor(n*y).astype('i')
    u,v = n*x-a,n*y-b
    u,v = u*u*(3-2*u),v*v*(3-2*v)
    top = grid[b,a]*(1-u)+grid[b,(a+1)%n]*u
    bottom = grid[(b+1)%n,a]*(1-u)+grid[(b+1)%n,(a+1)%n]*u
    return (top*(1-v)+bottom*v).astype('f')


def split(u,v,n):
    i,j = np.floor(u*n).astype('i'),np.floor(v*n).astype('i')
    a,b = u*n-i,v*n-j
    ox,oz,r = rng.uniform(.14,.86,(3,n,n)).astype('f')
    first,second,value = (np.full_like(u,10) for _ in range(3))
    for di in (-1,0,1):
        for dj in (-1,0,1):
            p,q = (j+dj)%n,(i+di)%n
            dist = np.hypot(ox[p,q]+di-a,oz[p,q]+dj-b)
            value = np.where(dist<first,r[p,q],value)
            first,second = np.minimum(first,dist),np.minimum(second,np.maximum(first,dist))
    return (second-first), value


def warp():
    return sum(noise(n)*(.097/n) for n in (6,11,28,56,145,263))


u = x+warp()
v = y+warp()
wide,r = split(u,v,12)
fine,s = split(u-v,v+u,31)
large = np.clip(1-wide*7.,0,1)**1.7
small = np.clip(1-fine*4.,0,1)**1.6
texture = noise(68)*.05+noise(133)*.036+noise(276)*.021
g = large*(.72+.42*noise(13)) + small*(.29+.18*noise(29))
b = .51*r+.26*s+.13+.18*noise(24)+texture
h = .38*r+.16*s+.08*noise(29)+.21+.12*noise(9)-g*.26+texture
img = np.clip(np.stack([h,g,b],axis=-1),0,1)
src = struct.pack('<II',size,size)+np.uint8(np.rint(img*63)*4).tobytes()
path = Path(__file__).resolve().parents[2]/'atlas/facets.dat'
path.write_bytes(struct.pack('<I',len(src))+zlib.compress(src,7))
