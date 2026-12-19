"""Edge-stitched ground triangles, and a separate far skyline sampled from USGS 1 arc second DEMs."""
import sys,functools,os
from ground import *
from form import normals,unit

import ctypes as c
def gridfaces(rows,cols):
 q=np.arange(rows*cols,dtype='i').reshape(rows,cols)[:-1,:-1].reshape(-1)
 return (np.stack([q,q+cols,q+cols+1,q,q+cols+1,q+1],-1)).reshape(-1,3)
@functools.lru_cache(None)
def patch(step,w,e,n,s):
 # Unit is 1/2 metre. Split the edge where it touches a finer neighbour.
 keys={};tris=[]
 def key(x,z):
  pt=(int(x),int(z))
  if pt not in keys:keys[pt]=len(keys)
  return keys[pt]
 for j in range(0,16,step):
  for i in range(0,16,step):
   a,b,c,d=(i,j),(i,j+step),(i+step,j+step),(i+step,j)
   k=[key(*a)]
   if not i and w<step:k.append(key(i,j+step//2))
   k.append(key(*b))
   if j+step==16 and s<step:k.append(key(i+step//2,j+step))
   k.append(key(*c))
   if i+step==16 and e<step:k.append(key(i+step,j+step//2))
   k.append(key(*d))
   if not j and n<step:k.append(key(i+step//2,j))
   if len(k)==4:
    if (i+j)//step%2:tris.extend([[k[0],k[1],k[2]],[k[2],k[3],k[0]]])
    else:tris.extend([[k[1],k[2],k[3]],[k[3],k[0],k[1]]])
   else:
    mid=key(i+step//2,j+step//2)
    for a,b in zip(k,k[1:]+k[:1]):tris.append([mid,a,b])
 return np.array(list(keys),np.int32),np.asarray(tris,np.int32)
def floorblocks(rect=None):
 field=load()
 dy,dx=np.gradient(field[:,:,0],DX)
 # Variable density follows the human-authored line. Reuse all edges exactly.
 val=field[8::16,8::16];dist=np.minimum(val[:,:,1],val[:,:,2])
 # The painted road and walk falloff fields clamp at 25 m. Restore true distances outside those fields.
 dist=np.where(dist<19.,dist,18.+8*distance_transform_edt(dist>=19.))
 dens=np.pad(np.where(dist<8,1,np.where(dist<30,2,4)),1,mode='edge')
 if rect:
  u0,v0,u1,v1=rect
 for z in range(0,H,32):
  for x in range(0,W,32):
   if rect and not (u0<x+x0+32 and x+x0<u1 and v0<z+z0+32 and z+z0<v1):continue
   i=(z//8)+1;j=(x//8)+1
   points=[];indices=[];count=0
   for iz in range(4):
    for ix in range(4):
     a,b=i+iz,j+ix
     P,I=patch(*map(int,(dens[a,b],min(dens[a,b],dens[a,b-1]),min(dens[a,b],dens[a,b+1]),min(dens[a,b],dens[a-1,b]),min(dens[a,b],dens[a+1,b]))))
     points.append(P+[2*x+ix*16,2*z+iz*16]);indices.append(I+count);count+=len(P)
   keys,remap=np.unique(np.concatenate(points)@[1,XW],return_inverse=True)
   k,l=keys//XW,keys%XW
   f=remap.reshape(-1)[np.concatenate(indices)].astype(np.int32)
   d=field[k,l]
   p=np.column_stack([X[l],d[:,0],Z[k]])
   n=unit(np.column_stack([-dx[k,l],np.ones_like(dx[k,l]),-dy[k,l]]))
   uv=d[:,2:4].copy()
   brush=np.clip((d[:,1]+3.5)/7,0.,1.)
   fold=smooth((1.-n[:,1])/.094)
   ink=np.column_stack([brush,fold,np.ones_like(fold),np.ones_like(fold)])
   # One draw per contiguous land patch.
   yield (x+x0,z+z0),(p,f,n,ink,uv)
