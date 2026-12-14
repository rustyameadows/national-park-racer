"""Match the shared coarse/fine edge samples, including baked light and AO."""
from pathlib import Path
import struct,numpy as np
def process(source,target,rings):
 data=bytearray(Path(source).read_bytes())
 chunks=[]
 pos=0
 while pos<len(data):
  n,k=struct.unpack_from('<II',data,pos)
  pos+=8
  p=np.frombuffer(data,'<f4',3*n,pos).reshape(-1,3)
  pos+=12*n
  uv=np.frombuffer(data,'<f4',2*n,pos).reshape(-1,2)
  pos+=8*n+4*k
  chunks.append((p,uv))
 for i,(r,step) in enumerate(rings[:-1]):
  for j in (0,2):
   for sign in (-1,1):
    b=[]
    for p,uv in chunks[4*i+4:4*i+8]:
     sel=(np.round(p[:,j]/1.62)==sign*r)&(np.round(abs(p[:,2-j])/1.62)<=r)
     if i==4:sel&=np.round(p[:,2-j]/1.62)%768==0
     b.append(np.column_stack((p[sel,2-j],p[sel,1],uv[sel])))
    b=np.vstack(b)
    b=b[np.argsort(b[:,0])]
    for p,uv in chunks[4*i:4*i+(8 if i==4 else 4)]:
     sel=(np.round(p[:,j]/1.62)==sign*r)&(np.round(abs(p[:,2-j])/1.62)<=r)
     for k,v in enumerate([p[:,1],uv[:,0],uv[:,1]]):
      v[sel]=np.interp(p[sel,2-j],b[:,0],b[:,k+1])
 temp=Path('stitched.dat');temp.write_bytes(data);temp.replace(target)
if __name__=='__main__':
 import json
 process('../../nightshift/horizon.dat','../../nightshift/horizon.dat',json.load(open('sources.json'))['rings_radius_and_spacing_m'])
