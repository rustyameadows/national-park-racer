from scene_data import *
import subprocess,struct
def bake_cast(p='cast'):
 s=Scene(p)
 headers=[];verts=defaultdict(list)
 for uid,rec,t,ink,obj in s.iter():
  car=rec['car']
  if car<0:continue
  v,n,c,uv,idx=obj;k=uid[2];a=rec['actor']
  tf=t[0];o=np.zeros(3,'f')
  pt=v@tf[:,:3].T+(tf[:,3]-o)
  nm=n@np.linalg.inv(tf[:,:3])
  valid=k not in [20,22] and rec['label']!='Cornea'
  verts[car].append((a,uid[1],pt,nm,idx if valid else None,valid))
 here=Path('bake')/p;here.mkdir(exist_ok=True)
 with (here/'posed.bin').open('wb') as f:
  for i in range(12):
   tx=[];ns=[];ids=[];total=0
   for a,m,pt,n,idx,valid in verts[i]:
    tx.append(pt);ns.append(n)
    if idx is not None:ids.append(idx+total)
    headers.append((a,m,len(pt),valid))
    total+=len(pt)
   faces=np.concatenate(ids)
   f.write(struct.pack('II',total,len(faces)))
   for arr in (tx,ns):np.concatenate(arr).astype('f').tofile(f)
   faces.astype('<u4').tofile(f)
 subprocess.run(['bake/vehicle',str(here/'posed.bin'),str(here/'posed.ao')],check=True)
 aa=np.fromfile(here/'posed.ao','u1')
 assert len(aa)==sum(h[2]for h in headers)
 j=0
 with (here/'ao.dat').open('wb') as f:
  for a,m,n,valid in headers:
   val=aa[j:j+n];j+=n
   f.write(struct.pack('<III',a,m,n))
   f.write(val.tobytes() if valid else bytes([255])*n)
 print(p,len(headers),len(aa),np.percentile(aa,[2,10,50,90,96]))


if __name__=="__main__":bake_cast()
