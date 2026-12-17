from pathlib import Path
import sys, zlib, numpy as np, struct
def load(idx,folder="raw"):
  raw=Path(f'{folder}/{idx}.raw').read_bytes()
  k=0
  while k<len(raw):
    g,s,n,l=struct.unpack_from('<iiii',raw,k);k+=16
    p=np.frombuffer(raw,'<f4',n*3,k).reshape(-1,3);k+=12*n
    v=np.frombuffer(raw,'<f4',n*3,k).reshape(-1,3);k+=12*n
    c=np.frombuffer(raw,'<f4',n*4,k).reshape(-1,4)[:,:3];k+=16*n
    f=np.frombuffer(raw,'<i4',l,k).reshape(-1,3);k+=4*l
    yield g,s,p,v,c,f
# Keep disjoint moving parts separate. Collapse sub-pixel features by material
# in each part's bind space. Split eyes out to allow a real animated blink.
def simplify(g,s,p,v,c,f):
  step=[.032,.023,.021,.038,.038,.110][g]
  if s==9:step=.008
  if s==4:step=.023
  if s in (10,11):step=.017
  ijk=np.rint(p/step).astype('int32')+512
  key=ijk[:,0]*1024*1024+ijk[:,1]*1024+ijk[:,2]
  if s in (9,10,11,8):key=key.astype('int64')*64+(c[:,0]*3.999).astype('int64')*16+(c[:,1]*3.999).astype('int64')*4+(c[:,2]*3.999).astype('int64')
  _,first,new=np.unique(key,return_inverse=True,return_index=True)
  order=np.argsort(first)
  remap=np.empty_like(order);remap[order]=np.arange(len(order));new=remap[new.ravel()]
  center=np.bincount(new)
  def avg(x):return np.column_stack([np.bincount(new,channel)/center for channel in x.T])
  x=avg(p);norm=avg(v);length=np.linalg.norm(norm,axis=1,keepdims=True);norm=np.where(length<.1,v[first[order]],norm)
  norm/=np.maximum(.001,np.linalg.norm(norm,axis=1,keepdims=True))
  rgb=avg(c)
  t=new[f]
  t=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])]
  _,unique=np.unique(np.sort(t,1),axis=0,return_index=True);t=t[np.sort(unique)]
  used,t=np.unique(t,return_inverse=True)
  return x[used],norm[used],np.column_stack((rgb[used],np.full(len(used),s/15.))),t.reshape(-1,3)
def run(i):
  pieces=[[] for _ in range(5)]
  before=0
  for g,s,p,v,c,f in load(i):
    before+=len(f)
    if g>4:continue
    x,n,col,t=simplify(g,s,p,v,c,f)
    if len(t):
     pieces[g].append((x,n,col,t))
  cloud=[(p,v,c,t) for g,s,p,v,c,t in load(i,'far') if s!=4]
  p,n,c,t=zip(*cloud)
  x=np.vstack(p);norm=np.vstack(n);col=np.vstack(c)
  idx=np.vstack([f+k for f,k in zip(t,np.cumsum([0]+list(map(len,p))))])
  pieces.append([simplify(5,1,x,norm,col,idx)])
  raw=bytearray()
  tris=[]
  for group in pieces:
    p,n,c,t=zip(*group)
    v=np.vstack(p);norms=np.vstack(n);rgb=np.vstack(c)
    # Quantize components to reduce transfer size, split channels for delta compression.
    idx=np.vstack([f+k for f,k in zip(t,np.cumsum([0]+list(map(len,p))))])
    raw+=struct.pack('<ii',len(v),idx.size)
    for x,scale in ((v,2048),(norms,64),(rgb,255)):
      raw+=(np.rint(x*scale)/scale).astype('<f4').tobytes()
    raw+=idx.astype('<i4').tobytes()
    tris.append(len(idx))
  blob=struct.pack('<I',len(raw))+zlib.compress(raw,7)
  Path('../packed/cars').mkdir(exist_ok=True,parents=True)
  Path(f'../packed/cars/{i}.dat').write_bytes(blob)
  print(i,before,'->',sum(tris)+sum(tris[-2:]),len(blob),tris)
if __name__=='__main__':
 for i in range(12):run(i)
