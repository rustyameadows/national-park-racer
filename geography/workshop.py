"""Seamless physical detail tiles for the racer and trackside materials.
Run in a development project with Python, NumPy and SciPy. All dimensions in
these recipes are in texels. Keep the tile at 1024 square for the shaders.
"""
from pathlib import Path
import zlib
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree

out=Path(__file__).resolve().parents[1]/'materials'
out.mkdir(exist_ok=True)
rng=np.random.default_rng(32593)
N=1024
y,x=np.indices((N,N),dtype=float)
tau=2*np.pi
def norm(a):
    return (a-a.mean())/a.std()

def grain(h=0,w=None):
    a=rng.normal(size=(N,N))
    return norm(ndi.gaussian_filter(a,(h,w if w is not None else h),mode='wrap')) if h else a

def sample(a,u,v):
    return ndi.map_coordinates(a,(v,u),order=1,mode='grid-wrap')

def tile(name,*maps):
    b=np.stack([np.clip(.5+norm(a)*.171,0,1) for a in maps],axis=-1)
    (out/(name+'.dat')).write_bytes(zlib.compress(np.rint(b*255).astype('u1').tobytes(),6))

# Laid hair in tufts, with a low-frequency wave and pairs of short bright
# and dark strands. The two frequencies give the grain direction at distance.
u=x+11*grain(37)+2.1*grain(12)+.39*grain(3)
v=y+8*grain(23)
fur=sample(grain(16,1)*.74+grain(24,4)*.49+grain(4,.4)*.49,u,v)+grain(8)*.16+grain()*.19
# Matted wool. Multiple orientations interlock in the plane of the cloth.
felt=grain(12)*.46+grain(4)*.29+grain(1.2)*.39+grain()*.46
for a,b in [(1,0),(0,1),(1,-1),(1,1),(2,1),(-1,2),(3,-1),(-1,3)]:
    l=np.hypot(a,b)
    felt+=sample(grain(8*l,.7),a*x-b*y+.25*grain(5),b*x+a*y)*.26
# Vulcanized rubber pores, abrasion and tiny aggregate inclusions.
rubber=grain(9)*.42+grain(2.1)*.64+grain()*.54-2.4*np.maximum(0,grain(1)-1.05)
# Pebbled hide. Warp the distance to a cell edge rather than the height.
def cells(u,v,num):
    q=np.stack((u%N,v%N),axis=-1)
    d=cKDTree(rng.random((num,2))*N,boxsize=N).query(q,k=2,workers=3)[0]
    return d[:,:,1]-d[:,:,0]
crack=cells(x+3.5*grain(12)+.72*grain(2),y+5*grain(16)+.47*grain(2.4),5700)
hide=.72*grain(2.3)+.45*grain(6)+.38*grain()-3.8*np.exp(-crack*.46)
tile('nap',fur,felt,rubber,hide)

# Rib-knit chevrons. Each side of a loop has opposite twist. A small
# wave in the courses and a periodic variation in tension prevent a grid.
u=(x+grain(32)*1.9+.32*grain(2.1))/32.
v=(y+2.2*grain(32)+.27*grain(3))/32.
s=u%1.-.5
d=v-.98*(np.sqrt(.009+s*s)-.09)
loop=np.sin(tau*d)
twist=np.sin(tau*(12*d+np.abs(s)*11))
knit=1.22*loop-.27*loop**2-.65*np.cos(tau*2*u)+.25*twist+grain(1.5)*.17+grain()*.19
u=x/12.8+.032*grain(12);v=y/12.8+.034*grain(14)
a=np.cos(u*tau);b=np.cos(v*tau)
top=np.sin(tau*(u-v)/4)
canvas=np.maximum(a,b)*1.14+.52*(a-b)*top+.32*grain(2)+.29*grain()+.29*grain(12)
polish=grain(15)*.2+grain(1.6)*.31+grain(.36,9)*.64+grain()*.22+grain(4)*.31
wear=grain(6)*.49+grain(21)*.71+grain(1.3)*.43+grain()*.26-np.maximum(0,grain(1.,42)-1.33)*1.7
tile('loom',knit,canvas,polish,wear)
