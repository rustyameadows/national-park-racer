import numpy as np,os,subprocess,ctypes as c
from pathlib import Path
import fast_simplification as fast
from scipy.ndimage import map_coordinates,gaussian_filter
from skimage.measure import marching_cubes
import time
deg=np.pi/180
def unit(a):return a/np.maximum(1e-12,np.linalg.norm(a,axis=-1,keepdims=True))
def normals(p,f):
 a,b,c_=p[f[:,0]],p[f[:,1]],p[f[:,2]]
 n=np.cross(b-a,c_-a);N=np.zeros_like(p)
 for i in range(3):
  for ch in range(3):N[:,ch]+=np.bincount(f[:,i],n[:,ch],minlength=len(p))
 return unit(N)
def clean(p,f):
 ok=np.any(np.diff(f,axis=1)==0,axis=1)|(f[:,0]==f[:,2])
 f=f[~ok];u,remap=np.unique(f.ravel(),return_inverse=True)
 f=remap.reshape(-1,3);p=p[u]
 return p.astype('<f4'),f.astype('i4')
def reduce(p,f,nt):
 if len(f)>nt:
  p,f=fast.simplify(np.ascontiguousarray(p,dtype=np.float64),f.copy().astype(np.int32),target_count=int(nt),agg=5.5)
 return clean(p,f)
def local_vec(p,angle=33):
 si,co=np.sin(deg*angle),np.cos(deg*angle)
 return p @ np.array([[-co,0,si],[0,1,0],[si,0,co]],dtype='f4')
def place(p):return local_vec(p)+np.array([44.7,0,-10.4],dtype='f4')
def signed_norm(p,f):
 return np.einsum('ij,ij->',p[f[:,0]],np.cross(p[f[:,1]],p[f[:,2]]))/6
def surface_details(p,f,scale=1.,seed=1277):
 rng=np.random.default_rng(seed)
 n=normals(p,f)
 v=np.zeros(len(p),np.float32)
 for freq,amp in [(.74,.033),(1.83,.015),(4.53,.0073),(8.06,.0037),(15.,.0017)]:
  data=rng.normal(0,1,(32,32,32)).astype('f4')
  v+=amp*map_coordinates(data,(p*freq/scale).T,order=3,mode='grid-wrap')
 return p+v[:,None]*n*scale
def build(step=.047):
 path=Path('dist/carve.so')
 if not path.exists() or path.stat().st_mtime < Path('art/skull.cpp').stat().st_mtime:
  subprocess.run(['g++','-std=c++20','-Ofast','-fPIC','-shared','-fopenmp','-o',str(path),'art/skull.cpp'],check=True)
 proc=c.CDLL(str(path.resolve())).carve
 proc.argtypes=[c.c_void_p]+3*[c.c_int]+4*[c.c_float];proc.restype=None
 corner=np.array([-5.65,-1.95,-5.]);size=np.ceil(np.array([12.,14.81,10.2])/step).astype(int)
 buf=np.empty(size,np.float32)
 start=time.monotonic();proc(buf.ctypes.data,*size,step,*corner)
 print(buf.shape,'carved',time.monotonic()-start,flush=True)
 p,f,n,v=marching_cubes(buf,0,allow_degenerate=False);del buf
 p=p*step+corner
 p,f=clean(p,f)
 if signed_norm(p,f)<0:f=f[:,[0,2,1]]
 # Slight hand-cut unevenness lives on the skin, never in the survey data.
 p=surface_details(p,f)
 p=place(p);f=f[:,[0,2,1]].copy()
 for tag,count in [('hero',116000),('mid',21000),('far',4200)]:
  q,g=reduce(p,f,count);print(tag,q.shape,g.shape,'volume',signed_norm(q-[44.,5.,-10.],g),flush=True)
  np.savez('dist/skull-'+tag+'.npz',p=q,f=g,n=normals(q,g))
if __name__=='__main__':
 import sys
 build(float(sys.argv[1])if len(sys.argv)>1 else .05)
