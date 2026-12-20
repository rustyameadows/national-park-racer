import json,sys,os,math
from collections import defaultdict,Counter
from pathlib import Path
import numpy as np
# Scale irises along the curved eye so the clear cap and limbal ring stay
# seated at every angle of the gaze. The same change reaches the AO bake.
IRIS=[1.226,1.045,1.19,1.012,1.097,1.108,1.064,1.095,1.035,1.112,1.065,1.084]
def optics(v,n,driver):
 r=IRIS[driver]
 q=v.copy()
 q[:,:2]*=r
 q[:,2]=-np.sqrt(np.sum(v*v,axis=1)-np.sum(q[:,:2]**2,axis=1))
 # Inverse-transpose of z' = -sqrt(z²+(1-s²)(x²+y²)).
 a=n.copy()
 a[:,:2]=(n[:,:2]-(1.-r*r)*v[:,:2]*n[:,2:3]/v[:,2:3])/r
 a[:,2]=n[:,2]*q[:,2]/v[:,2]
 a/=np.maximum(1e-6,np.linalg.norm(a,axis=1,keepdims=True))
 assert np.isfinite(a).all() and np.isfinite(q).all()
 return q,a

class Scene:
 def __init__(self,park):
  self.park=park
  root=Path('scene',park)
  self.data=json.loads((root/'raw.json').read_text())
  self.buf=np.memmap(root/'raw.bin','f4','r')
  self.name=park[:4]
  self.walk=park.endswith('-walk')
  self.J=self.name in ('JOTR','BRCA','WHSA','SUCR')
  self.meshdata={}
  self.sun=np.array(self.data['sun'])
  self.shaders=[Path(m.get('path','')).stem for m in self.data['shaders']]+['']
  self.road=self.shaders.index('road') if 'road' in self.shaders else -1
 def read(self,d,k=3,dt='f'):
  offset,n=d
  if n==0:return None
  return self.buf[offset//4:offset//4+n*k].view(dt).reshape(-1,k)
 def code(self,rec,mat):
  name=rec['tag'];sh=mat['shader']
  shader=self.shaders[sh]
  if name=='kart':return 28 if rec['label']=='Cornea' else 16+int(mat['props'].get('surface',6))
  if name=='roadside':return (3,5,6)[sh-self.road]
  if shader in ('inlet','volcanic_basin','volcanic_bubble'):return 11
  if shader=='ridge':return 0
  if shader=='falls':return 13
  if shader=='volcanic_steam':return 14
  if shader=='canopy':return 10
  if shader=='meadow':return 9
  if shader=='grove':return 8
  return {'horizon':0,'terrain':1,'land':1,'landmarks':2,'shore':2,'pines':4,'flora':7,
          'grove':8,'meadow':9,'woodland':10,'ranger_station':5,'lost':5,'beacon':15,
          'boardwalk':5,'':5,'jotr':4,'olym':8,'yose':9,'volcanic':5}[name]
 def iter(self,hidecars=False):
  for rec in self.data['records']:
   if hidecars and (rec['car']>=0 or rec['tag'] in ('lost','beacon')):continue
   if rec['car']<0 and not rec['v'] and rec['tag'] not in ('lost','beacon'):continue
   if 'mm' in rec:
    if rec['count']==0:continue
    assert rec['mm'][1]>=rec['stride']*rec['count']
    mm=self.read(rec['mm'],1).reshape(-1,rec['stride'])[:rec['count']]
    assert np.max(np.abs(mm))>0
    trans=mm[:,:12].reshape(-1,3,4)
    col=mm[:,12:16] if rec['stride']>12 else np.ones((len(mm),4),'f')
    assert np.allclose(np.eye(4)[:3,:].reshape(12),rec['m'])
   else:
    trans=np.array(rec['m'],'f').reshape(1,3,4)
    col=np.ones((1,4),'f')
   for i,(desc,im) in enumerate(zip(self.data['meshes'][rec['mesh']]['groups'],rec['mats'])):
    if not desc:continue
    mat=self.data['materials'][im]
    kind=self.code(rec,mat)
    if self.park=='cast':
     if kind==25 and '/Iris/' in rec['path']:kind=29
     if rec['label'] in ('Smile','Lower bill') and i==0:kind=30
     if rec['label']=='Upper bill' or (rec['label']=='Lower bill' and i==1):kind=31
    uid=(rec['mesh'],i,kind)
    yield uid,rec,trans,col,self.mesh(uid,rec['car'])
 def mesh(self,uid,driver=-1):
  if uid not in self.meshdata:
   mesh,i,kind=uid
   desc=self.data['meshes'][mesh]['groups'][i]
   v,n,c,uv,idx,uv2=[self.read(d,k,typ) for d,k,typ in zip(desc,[3,3,4,2,1,2],'ffffif')]
   if self.park=='cast' and kind in (28,29):v,n=optics(v,n,driver)
   if idx is None:idx=np.arange(len(v),dtype='i')
   self.meshdata[uid]=(v,n,c,uv,idx.reshape(-1,3))
  return self.meshdata[uid]
def geometry(park):
 s=Scene(park)
 b=Path('bake')/park;b.mkdir(exist_ok=True)
 cnt=Counter()
 with (b/'surface.bin').open('wb') as f:
  for (_,_,kind),rec,t,ink,(v,n,c,uv,idx) in s.iter(True):
   if kind in (0,11,13,14):continue
   mask={1:1,2:2,3:1,5:8,6:8,4:4,7:4,8:4,9:4,10:4}[kind]
   if kind==8:
    v=np.broadcast_to(v,(len(t),len(v),3)).copy()
    room=ink[:,2:3]
    frac=np.linalg.norm(v[:,:,[0,2]],axis=-1)/np.maximum(room,.001)
    pressure=np.maximum(0,frac-.68)
    limit=.68+.32*pressure/(pressure+.32)
    crown=np.clip((v[:,:,1]-ink[:,3:4])/4,0,1);crown=crown*crown*(3-2*crown)
    k=np.where((room>0)&(frac>.68),(limit/np.maximum(frac,.68))*(1-crown)+crown,1)
    v[:,:,0]*=k;v[:,:,2]*=k
   xyz=(v@t[:,:,:3].transpose(0,2,1)+t[:,None,:,3]).reshape(-1,3)
   tri=(idx[None,:,:]+(np.arange(len(t),dtype='i')*v.shape[-2])[:,None,None]).reshape(-1,3)
   cnt[kind]+=len(tri)
   np.asarray([len(xyz),len(tri),mask,kind],dtype='<u4').tofile(f)
   np.ascontiguousarray(xyz,'<f4').tofile(f);tri.astype('<u4',copy=False).tofile(f)
 print(park,cnt,flush=True)
 if s.walk:
  x,z,w,h=np.asarray(s.data['extra']['bounds'])*s.data['extra']['scale']
  road=np.concatenate([d[0] for uid,rec,t,ink,d in s.iter(True) if uid[2]==1])
  road=road[(road[:,0]>=x)&(road[:,2]>=z)&(road[:,0]<=x+w)&(road[:,2]<=z+h)]
 else:
  road=np.concatenate([d[0] for uid,rec,t,ink,d in s.iter(True) if uid[2]==3])
 lo=road.min(0);hi=road.max(0);sz=np.ceil(max((hi-lo)[[0,2]])+192)
 if s.walk:sz=max(w,h)
 else:x,z=(lo+hi)[[0,2]]*.5-sz*.5
 print('road extents',lo,hi,'grid',x,z,sz)
 (b/'bake.in').write_text(" ".join(map(str,[int(s.J),*s.sun,float(x),float(z),float(sz),math.floor(lo[1])-65,math.ceil(hi[1])+114])))
if __name__=='__main__':geometry(sys.argv[1])
