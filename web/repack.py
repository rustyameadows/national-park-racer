from pathlib import Path
import numpy as np,zlib,struct
src=Path('dev'); dst=Path('packed')
(dst/'lighting').mkdir(parents=True,exist_ok=True)
(dst/'bryce').mkdir(exist_ok=True)
from PIL import Image
def smaller(raw,w,h,n,side):
 a=np.frombuffer(raw,np.uint8,count=w*h*n).reshape(h,w,n)
 if n==1:a=a[:,:,0]
 return Image.fromarray(a).resize(side,Image.Resampling.LANCZOS).tobytes()
for name,w,ch in [('timber',2048,4),('felt',1024,1)]:
 f=name+'.dat'
 (dst/f).write_bytes(zlib.compress(smaller(zlib.decompress((src/f).read_bytes()),w,w,ch,(512,512)),8))
for path in (src/'lighting').glob('????.dat'):
 raw=path.read_bytes()
 w,h,l,e,s,step=struct.unpack('<IIIfff',raw[:24]);b=zlib.decompress(raw[24:])
 if w<=512:continue
 rgb=smaller(b,w,h,4,(w//2,h//2))
 if len(b)==6*w*h:rgb+=smaller(b[4*w*h:],w,h,2,(w//2,h//2))
 (dst/'lighting'/path.name).write_bytes(struct.pack('<IIIfff',w//2,h//2,len(rgb),e,s,step*2)+zlib.compress(rgb,8))
for pre in ['','bryce/']:
 with (src/(pre+'horizon.dat')).open('rb') as f, (dst/(pre+'horizon.dat')).open('wb') as out:
  while head:=f.read(8):
   n,m=struct.unpack('<II',head)
   v=np.fromfile(f,'<f4',3*n).reshape(-1,3);uv=np.fromfile(f,'<f4',n*2).reshape(-1,2)
   tris=np.fromfile(f,'<i4',m).reshape(-1,3)
   # Collapse alternate sampled grid lines, preserving boundaries of rings and holes.
   e=np.sort(np.vstack([tris[:,[0,1]],tris[:,[1,2]],tris[:,[0,2]]]),axis=1)
   unique,counts=np.unique(e[:,0]*n+e[:,1],return_counts=True)
   edge=unique[counts==1];bd=np.unique(np.r_[edge//n,edge%n])
   coords=np.stack([np.searchsorted(np.unique(v[:,i]),v[:,i]) for i in [0,2]],axis=1)
   cell=np.full(tuple(coords.max(0)+1),-1)
   cell[tuple(coords.T)]=np.arange(n)
   remap=cell[tuple((coords//2*2).T)]
   remap[bd]=bd; remap[remap<0]=np.where(remap<0)[0]
   t=remap[tris];t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,2]!=t[:,0])]
   keep,idx=np.unique(t.reshape(-1),return_inverse=True)
   out.write(struct.pack('<II',len(keep),len(idx)))
   out.write(v[keep].tobytes());out.write((np.round(uv[keep]*127)/127).tobytes());out.write(idx.astype('<i4').tobytes())
 a=np.fromfile(src/(pre+'elevation.dat'),'<f')
 (dst/(pre+'elevation.dat')).write_bytes((np.round(a*25)/25).tobytes())
