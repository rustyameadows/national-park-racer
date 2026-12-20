"""Bake the assembled Skull Rock site independently of driver selection.
All geometry and its contact map are authored in metres. World units match JOTR.
"""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import numpy as np,os,sys,time,json,gzip,ctypes as c
from studio import prepare,hero
from granite import read_file,Stone
from form import local_vec,place,normals,unit
from ground import *
from landform import floorblocks
from collections import defaultdict
S=1.62
folder=Path("web")
intfmt=np.dtype([("p","<3f4"),("n","4i1"),("ink","4u1"),("uv","2f4"),("kind","u2"),("id","u2")])
# Same positions, poses and normals. UVs for the world are binary16 pairs.
# Actor addresses use integer lanes throughout, including the 21,592 morph slots.
wirefmt=np.dtype([("p","<3f4"),("n","4i1"),("ink","4u1"),("raw","<2u2"),("kind","<u2"),("id","<u2")])
def compact(vertices):
 out=np.empty(len(vertices),wirefmt)
 for k in ['p','n','ink','kind','id']:out[k]=vertices[k]
 uv=vertices['uv']
 if vertices['kind'][0]>=16:
  assert np.all(uv==uv.astype('u2'))
  out['raw']=uv.astype('u2')
 else:
  assert np.all(vertices['kind']<16)
  assert np.isfinite(uv).all() and np.abs(uv).max()<65504
  out['raw']=uv.astype('<f2').view('<u2')
 return out
smoke={}
identity=np.array([1.,0.,0.,0.,0.,1.,0.,0.,0.,0.,1.,0.,1.,1.,1.,1.],'f4')
def combine(mm):
 if len(mm)==1:return mm[0]
 vtx=0;indices=[]
 for m in mm:
  indices.append(m[1]+vtx)
  vtx+=len(m[0])
 return tuple(np.concatenate([m[i]for m in mm]) if i!=1 else np.concatenate(indices) for i in range(5))
def pack(m,k):
 p,f,n,ink,uv=m
 out=np.zeros(len(p),intfmt)
 out['p']=p*S
 out['n'][:,:3]=np.rint(np.clip(n,-1,1)*127).astype('i1')
 if k==5:
  out['n'][:,3]=np.rint(smoke[id(p)]*127).astype('i1')
 out['ink']=np.rint(np.clip(ink,0,1)*255).astype('u1')
 out['uv']=uv
 out['kind']=k
 return out,f.astype('u4',copy=False)
def chunk(name,buf):
 path=folder/(name+'.gz')
 head=np.ascontiguousarray(buf)
 path.write_bytes(gzip.compress(head.tobytes(),2,mtime=0))
 return path.name
def block(tag,array,w=0,budget=6048000):
 a=np.ascontiguousarray(array).view('u1').reshape(-1,w or 1)
 n=max(1,budget//(w or 1))
 def run(i):
  mat=a[i:i+n].T
  return (chunk(tag+str(i//n),mat),i*(w or 1),mat.shape[1],w)
 with ThreadPoolExecutor(5) as pool:p=list(pool.map(run,range(0,len(a),n)))
 return {'size':a.nbytes,'chunks':p}
def feature(name):
 p,f,n,_=hero(name)
 q=local_vec(p-place([0,0,0]))
 x,y,z=q.T
 ink=np.empty((len(p),4),'f')
 ink[:,0]=.59+.053*np.sin(x*.94+y*.3-z*.56)
 ink[:,1]=.049+.052*np.sin(y*1.5+x*.4)+.036*np.sin(z*7)
 ink[:,2]=.41
 ink[:,3]=1.
 return p,f,n,ink,np.column_stack([np.clip((y+.65)/12.66,0.,1.),np.zeros_like(y)])
def steps():
 # CLI image 5, fitted to the walkInterpretation curve. The lip heights
 # are relative to the final sand, so the steps travel with any grade edit.
 # Only the leading edge shows. The tires can roll up the continuous slope.
 relief=load()[:,:,0]
 gaps={'T1':.09,'T1b':.081,'T2':.087,'T3':.097,'T4':.058,'T5':.072,'T6':.08,'T7':.092,'T8':.077}
 for i,row in enumerate(foot['treadEdges']):
  key=row['id']
  a,b=np.array([row['a'],row['b']])[:,:2]-origin
  u=b-a
  yaw=np.degrees(np.arctan2(u[1],u[0]))
  parts={'T2':(0,.716,1.),'T3':(0,.512,1.),'T8':(0,.31,.67,1.)}.get(key,(0.,1.))
  for j,(left,right) in enumerate(zip(parts,parts[1:])):
   p=a+.5*(left+right)*u
   y=grade(relief,p[None])[0]
   width=np.linalg.norm(u)*(right-left)-.013
   tint=(.78,.685,.74,.702,.596,.77,.792,.755,.654)[i]-.04*j
   yield Stone('sill' if key in ('T1b','T8') else 'table',*p,y+gaps[key]*.693,width,
               .306 if i<4 else .239,.286,yaw-2+j*3,0.,6.,tint,2*i+j,'Trail lip '+key)
def site():
 stones=[]
 for fn in sorted(Path("art").glob("*.stones")):stones.extend(read_file(fn.stem))
 if Path("src/gardens.py").exists():
  from gardens import arrange
  stones.extend(arrange())
 return stones
def flights(stones):
 box=defaultdict(list)
 for stone in stones:
  x,z=stone.x,stone.z
  box[int(x//20),int(z//20)].append(stone)
 guide=cKDTree(np.concatenate([base,road,*[p[:,:2] for p in (*camp_roads,*walks[1:])]]))
 for key,data in box.items():
  gaps=guide.query([[a.x,a.z] for a in data])[0]
  mm=[[],[],[]]
  for i,a in enumerate(data):
   size=max(a.width,a.h,a.depth)
   away=gaps[i]-.5*size
   limit=15 if away<=29 else 11 if away<62 else 8 if away<92 else 6 if away<155 else 5
   n=max(4,min(limit,round(5.1+size*.72)))
   for q,j in enumerate([n,max(3,round(n*.53)),max(2,round(n*.301))]):
    mm[q].append(a.faces(j))
  yield key,[combine(rows)for rows in mm]
class World:
 def __init__(self,park='JOTR'):
  self.park=park
  self.spec={'files':{}}
  self.pool=[]
  self.clusters=[]
  self.places=[identity.copy()]
  self.key=len(self.places)-1
  self.scene=prepare()
  self.scene.aperture.argtypes=[c.c_int,c.c_int]+[c.c_void_p]*3
  self.scene.skylight.argtypes=[c.c_int,c.c_int,c.c_void_p,c.c_void_p]
  self.scene.height_grid.argtypes=[c.c_int,c.c_int,c.c_float,c.c_float,c.c_float,c.c_void_p]
  self.mem=[]
  self.watermark=time.monotonic()
  self.sun=np.array([-.901,.442,.217],dtype='f')
  self.sun/=np.linalg.norm(self.sun)
  self.fetch=1512.
  self.left=-384.-self.fetch*.5;self.north=288.-self.fetch*.5
 def log(self,*a):print(f'{time.monotonic()-self.watermark:.1f}s',*a,flush=True)
 def attach(self,m,tint,mask):
  p,f,n,ink,uv=m
  p=np.ascontiguousarray(p,dtype='f');f=np.ascontiguousarray(f,dtype='i')
  self.mem.append((p,f))
  return self.scene.mesh(len(p),len(f),p.ctypes.data,f.ctypes.data,0,*tint,mask)
 def put(self,m,k,group='surface',lod=None,fence=None,instances=None,bounds=None):
  # Queue, then trace all near LOD vertices in a shared occlusion structure.
  p,f,n,ink,uv=m
  if bounds is None:
   mi=p.min(0);ma=p.max(0);bounds=[(ma+mi)*.5,(ma-mi)*.5+.15]
  m=(np.ascontiguousarray(p,dtype='f'),np.ascontiguousarray(f,dtype='i'),np.ascontiguousarray(n,dtype='f'),np.ascontiguousarray(ink,dtype='f'),np.ascontiguousarray(uv,dtype='f'))
  if fence:
   flags={1:([.534,.311,.167],1),2:([.5,.322,.207],2),4:([.247,.154,.093],4)}
   self.attach(m,*flags[fence])
  instance=(self.key,1) if instances is None else instances
  self.pool.append((m,k,group,instance,bounds,lod or (0,0)))
 def clone(self,k,detail,poses,bounds):
  self.clusters.append((k,detail,poses,bounds))
 def make(self,rect=None):
  self.rect=rect
  self.log('start')
  kd=cKDTree(road)
  axis=unit(np.gradient(road,axis=0))
  def xz(p):return p[:,[0,2]]
  for name,m in ([] if "survey" in sys.argv else floorblocks(rect)):
   p,f,n,ink,uv=m
   if np.min(uv[:,0])<5.:
    coords=xz(p)
    dist,id=kd.query(coords)
    dif=coords-road[id];t=axis[id]
    uv[:,1]=t[:,0]*dif[:,1]-t[:,1]*dif[:,0]
    ink[:,2]=smooth((10.1-dist)*1.13)
   else:ink[:,2]=0.
   self.put(m,1,'ground',fence=1)
  self.log('ground',len(self.pool))
  for level,(name,limits) in enumerate(zip(('hero','mid','far'),[(0,48),(48,160),(160,0)])):
   self.put(feature(name),2,'rock',limits,2 if not level else None)
  if not rect:
   # These are flush paving courses. Flag as ground like the sand they
   # sit in. Side contact against each riser would stop a kart at rest.
   paving=list(steps())
   for n,limits in [(6,(0,56)),(3,(56,162)),(2,(162,0))]:
    self.put(combine([s.faces(n) for s in paving]),2,'rock',limits,fence=1 if n==6 else None)
  blockcount=0;stones=site()
  if rect:stones=[a for a in stones if rect[0]-20<a.x<rect[2]+20 and rect[1]-20<a.z<rect[3]+20]
  for key,lods in flights(stones):
   ps=np.concatenate([m[0] for m in lods]);mi=ps.min(0);ma=ps.max(0)
   for level,(m,limits) in enumerate(zip(lods,[(0,56),(56,162),(162,0)])):
    self.put(m,2,'rock',limits,2 if level==0 else None,bounds=[.5*(mi+ma),.5*(ma-mi)+.06])
   blockcount+=1
  self.log('rocks',blockcount,len(stones))
  if Path('src/fittings.py').exists():
   from fittings import build
   build(self)
  self.scene.bake()
  if Path('src/florist.py').exists() and 'bare' not in sys.argv and 'survey' not in sys.argv:
   from florist import plant_site
   plant_site(self)
  self.log('trace',len(self.mem),sum(len(t)for p,t in self.mem))
 def light(self,detail=1):
  for m,k,group,_,_,lod in self.pool:
   if k==5:
    p,f,n,ink,uv=m
    cap=np.ones_like(ink)
    self.scene.aperture(len(p),24 if detail>0 else 9,p.ctypes.data,n.ctypes.data,cap.ctypes.data)
    smoke[id(p)]=cap[:,3]
   if k in (1,2):
    p,f,n,ink,uv=m
    nq=(16 if k==1 else 40) if detail>0 else 6
    if lod[0]>0:nq=12
    self.scene.aperture(len(p),nq,p.ctypes.data,n.ctypes.data,ink.ctypes.data)
    if k==1 and hasattr(self,'canopy_shade'):
     ink[:,3]*=grade(self.canopy_shade,p[:,[0,2]])
  self.log('aperture')
  s=1024 if detail else 256
  buf=np.full((s*2,s*2,4),255,'u1')
  buf[:s,:,:3]=[137,126,111]
  buf[s:,:,0:2]=[0,170]
  scene=np.array([[self.left,-24.,self.north],self.sun,[self.fetch,101.,0.]],'f4')
  self.scene.skylight(s,40 if detail else 8,scene.ctypes.data,buf.ctypes.data)
  self.spec['files']['light']=block('irr',buf,4)
  self.spec['irr']=2*s
  self.log('illumination')
 def collision(self):
  heights=np.empty((2*ZH-1,2*XW-1),'f4')
  self.scene.height_grid(heights.shape[1],heights.shape[0],x0,z0,.25,heights.ctypes.data)
  np.save('dist/brows.npy',heights)
  self.log('rock mask',np.count_nonzero(heights>-99))
 def emit(self):
  spec=self.spec;f=spec['files']
  spec['sun']=self.sun.tolist()
  spec['map']=[x*S for x in [self.left,self.north,self.fetch,-24,101]]
  draws=[];buffers=[];ib=[];vb=[];ni=nv=0
  def flush():
   nonlocal ni,nv,ib,vb
   if ni==0:return
   tag=f'p{len(buffers)}'
   vertices=np.concatenate(vb);indices=np.concatenate(ib)
   self.log(tag,nv,ni//3)
   compacted=compact(vertices)
   f[tag+'v']=block(tag+'v',compacted,wirefmt.itemsize)
   short=indices.max()<65536
   if short:
    indices=indices.astype('<u2')
    if ni%2:indices=np.append(indices,np.uint16(0))
   f[tag+'i']=block(tag+'i',indices,indices.itemsize)
   f[tag+'i']['bits']=indices.itemsize*8
   buffers.append(tag);ib=[];vb=[];nv=ni=0
  last='ground'
  for m,k,g,inst,bounds,lod in self.pool:
   if g!=last or nv+len(m[0])>=3150000:flush()
   last=g
   v,i=pack(m,k)
   if np.min(i)<0 or np.max(i)>=len(v):raise IndexError(k)
   vl=[round(float(x)*S,3)for x in [*bounds[0],*bounds[1],*lod]]
   draws.append([k,int(i.size),ni,nv,*inst,*vl,0,len(buffers)])
   vb.append(v);ib.append(i.ravel());nv+=len(v);ni+=i.size
  flush()
  # Reuse each local mesh across patches with independent LOD ranges.
  vindex={}
  for k,detail,poses,bounds in self.clusters:
   base=len(self.places);self.places.extend(poses)
   for j,(m,limits) in enumerate(detail):
    key=id(m)
    if key not in vindex:
     v,i=pack(m,k)
     vindex[key]=[int(i.size),ni,nv]
     vb.append(v);ib.append(i.ravel());nv+=len(v);ni+=i.size
    vl=[round(float(x)*S,3)for x in [*bounds[0],*bounds[1],*limits]]
    draws.append([k,*vindex[key],base,len(poses),*vl,0,len(buffers)])
  flush()
  f['objects']=block('poses',np.array(self.places,'f'),64)
  spec.update({'stride':wirefmt.itemsize,'draws':draws,'groups':buffers,'instances':len(self.places)})
  (folder/'world.json').write_text(json.dumps(spec,separators=(',',':')))
  self.log('draws',len(draws),'mb',sum((folder/file).stat().st_size for d in f.values()for file,*_ in d['chunks'])/1e6)
def build():
 w=World()
 partial='crop' in sys.argv
 w.make((-134,-119,194,133) if partial else None)
 if "survey" in sys.argv:w.collision();return
 w.light(0 if 'quick' in sys.argv else 1)
 if not partial or 'collide' in sys.argv:w.collision()
 w.emit()
if __name__=='__main__':build()
