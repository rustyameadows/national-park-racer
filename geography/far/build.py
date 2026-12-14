"""Stitch four USGS regional elevation tiles onto the Hidden Valley 1 m grid."""
from pathlib import Path
import os,sys,struct,json
os.chdir(Path(__file__).parent)
sys.path[:0]=['../libs','../dem']
import numpy as np
from scipy.ndimage import map_coordinates,gaussian_filter,binary_erosion
from projection import lonlat
project=Path('../..')
local=np.load('../dem/hidden.npy',mmap_mode='r')
both=np.load('region.npy',mmap_mode='r')
src=json.loads(Path('region.json').read_text())
# The local 25x25 square covers tiles x=i*96 and z=-j*96 in real meters.
land={(i,-j) for i in range(-12,13) for j in range(-11,14)}
E0,N0,H0,M=576500,3764100,1270,1.62
def sat(a):return np.clip(a,0.,1.)
def smooth(a):
 a=sat(a)
 return a*a*(3-2*a)
def heights(axis):
 # Interpolate projected coordinates on a regular ~500 m lattice. Projection
 # curvature over one cell contributes less than a centimeter of XY error.
 ids=np.unique(np.r_[np.arange(0,len(axis),max(1,480//(axis[1]-axis[0]))),len(axis)-1])
 grid=np.array([[lonlat(E0+x,N0-z) for x in axis[ids]] for z in axis[ids]])
 pq=np.interp(np.arange(len(axis)),ids,np.arange(len(ids)))
 pos=np.meshgrid(pq,pq,indexing='ij')
 lon,lat=[map_coordinates(g,pos,order=1) for g in (grid[:,:,0],grid[:,:,1])]
 H=map_coordinates(both,[(34.35-lat)*3600-.5,(lon+116.60)*3600-.5],order=1)
 X,Z=np.meshgrid(axis,axis)
 row,col=2048.5+Z,2047.5+X
 alpha=smooth((np.minimum.reduce([row,col,4096-row,4096-col])-20)/177.)
 H+=alpha*(map_coordinates(local,[row,col],order=1,mode='nearest')-H)
 assert H.min()>-85 and H.max()<3000 and np.isfinite(H).all()
 return X,Z,H
out=open('ready.dat','wb')
nd=0
def emit(X,Z,H,light,relief,mask):
 global nd
 rows,cols=np.nonzero(mask)
 if rows.size==0:return
 first=(rows*X.shape[1]+cols)
 stride=X.shape[1]
 tri=first[:,None]+[0,1,stride,1,stride+1,stride]
 used,ix=np.unique(tri.ravel(),return_inverse=True)
 p=np.stack([X.ravel()[used],H.ravel()[used]-H0,Z.ravel()[used]],axis=1)*M
 lighting=np.stack([light.ravel()[used],relief.ravel()[used]],axis=1)
 out.write(struct.pack('<II',len(used),ix.size))
 out.write(p.astype('<f4').tobytes())
 out.write(lighting.astype('<f4').tobytes())
 out.write(ix.astype('<i4').tobytes())
 nd+=len(rows)*2
previous=0
# Dyadic rings share the same sampled heights. Align the vertices between
# the coarse samples with the adjacent triangle edges to avoid pinholes.
rings=[(1536,8),(3072,24),(6144,48),(12288,96),(24576,192),(32256,256)]
for num,(radius,step) in enumerate(rings):
 axis=np.arange(-radius,radius+1,step)
 X,Z,H=heights(axis)
 if num+1<len(rings):
  stride=rings[num+1][1]//step
  if num==4: stride=4
  for edge in (H[:,0],H[:,-1],H[0],H[-1]):
   edge[:]=np.interp(axis,axis[::stride],edge[::stride])
 if num==5:
  for k in [np.where(axis==-previous)[0][0],np.where(axis==previous)[0][0]]:
   for edge in (H[k,:],H[:,k]):
    edge[:]=np.interp(axis,axis[::3],edge[::3])
 # Horizon test towards the same west-southwest source as the scene light.
 zv,xv=np.gradient(H,step)
 sun=(.26+xv-.24*zv)/np.sqrt(1.+xv*xv+zv*zv)
 crest=np.zeros_like(H)
 for shift in [1,2,3,5,9,15,25]:
  if shift*step>3300:break
  shade=np.roll(H,(shift,-round(.24*shift)),axis=(1,0))-H-shift*step*.26
  shade[:,:shift]=0.
  if round(.24*shift)>0:shade[-round(.24*shift):]=0.
  crest=np.maximum(crest,shade)
 light=sat(1.30*sun)*(1.-.85*smooth(crest/23.))
 relief=sat(.5+(H-gaussian_filter(H,4))/(2.5*step))
 cx,cz=X[:-1,:-1]+step*.5,Z[:-1,:-1]+step*.5
 visible=np.maximum(abs(cx),abs(cz))>=previous
 if num==0:
  hidden=np.zeros_like(visible)
  for u,v in land:
   left=(u*96+radius)//step;top=(v*96+radius)//step
   hidden[top:top+12,left:left+12]=True
  visible=~binary_erosion(hidden,structure=np.ones((3,3)))
  # A lowered one-cell overlap fits behind the near mesh's existing hem.
  inner=np.zeros_like(H,dtype=bool)
  inner[1:-1,1:-1]=hidden[1:,1:] & hidden[:-1,1:] & hidden[1:,:-1] & hidden[:-1,:-1]
  H[inner]-=45.
 for a in [-1,1]:
  for b in [-1,1]:
   emit(X,Z,H,light,relief,visible & (a*cx>0)&(b*cz>0))
 print(radius,nd,out.tell(),flush=True)
 previous=radius
out.close()
from stitch import process
process('ready.dat',project/'horizon.dat',rings)
Path('sources.json').write_text(json.dumps(dict(credit="USGS, The National Map, 3DEP 1 arc-second seamless DEM, NAD83 / NAVD88",sources=src,local='../dem/hidden.json',projection='EPSG:26911',centre=[E0,N0,H0],scale=M,rings_radius_and_spacing_m=rings,triangles=nd),indent=2))
