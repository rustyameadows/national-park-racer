"""Insert an irregular layer in the existing surface, keeping the whole rock manifold.
Break each triangle along the same four fracture isolines, so the seam can turn the
corner of a boulder and catch the actual side light without a floating decal or lip.
"""
import numpy as np
from form import normals
def geology(m,strike,anchor,radius,emboss):
 p,f,n,ink,uv=m
 # Local signed distance from the plane gives the degree of exposure.
 d=(p-anchor)@strike
 if d.min()>radius*1.8 or d.max()<-radius*1.8:return m
 x,y,z=p.T
 u=np.sin(4.71*x+z*3.43)*np.sin(.3*y+z*1.23)
 d=d/radius+.32*u+.12*np.cos(7*x-11*z)
 d=d*(1.02+.175*np.sin(x*1.713-z*.77)+.161*np.sin(x*3.34+z*.941))
 attrs=np.column_stack([p,n,ink,uv,d])
 # Split vectorised batches on each isosurface. Each outgoing triangle preserves
 # original winding. The interpolants are shared in both triangles of each quad.
 for limit in [-1.12,-.81,.78,1.16]:
  d=attrs[:,12]
  A=d[f]>limit
  count=np.sum(A,axis=1)
  use=(count==1)|(count==2)
  if not np.any(use):continue
  one=A[use] if np.all(count[use]==1) else np.where(count[use,None]==2,~A[use],A[use])
  w=np.nonzero(one)[1];ii=np.arange(len(w));k=f[use]
  a,b,c=[k[ii,(w+j)%3]for j in range(3)]
  edges=np.sort(np.vstack([np.column_stack([a,b]),np.column_stack([a,c])]),axis=1)
  Q,key=np.unique(edges,axis=0,return_inverse=True)
  v1,v2=Q.T
  mix=((limit-d[v1])/(d[v2]-d[v1]))[:,None]
  joints=attrs[v1]+mix*(attrs[v2]-attrs[v1])
  ab,ac=(len(d)+key.reshape(2,-1))
  f=np.vstack([f[~use],np.stack([a,ab,ac],1),np.stack([ab,b,c],1),np.stack([ab,c,ac],1)]).astype('i')
  attrs=np.vstack([attrs,joints])
 p=attrs[:,:3].copy();x,y,z=p.T
 n=attrs[:,3:6];n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1.e-9)
 ink=attrs[:,6:10].copy()
 uv=attrs[:,10:12].copy()
 course=np.abs(attrs[:,12])
 face=np.clip((1.07-course)*3.74,0.,1.)
 rough=(.84+.127*np.sin(31*x-18*z)+.113*np.cos(30*z+14*y)+.16*np.sin(9*x+7*z))
 sep=(face*.89-.117)*np.clip((1.26-course)*6,0.,1.)
 p+=n*(sep*rough*emboss)[:,None]
 uv[:,1]=face*(.61+.15*np.sin(z*1.3+x*.79)+.16*np.sin(x*3.71-z*1.47));ink[:,1]+=np.clip((.131-np.abs(course-1.1))*3.59,0,.6)
 move=normals(p,f)
 n=n*(1.-.77*face[:,None])+move*(.77*face[:,None])
 n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),.001)
 return p.astype('f'),f,n.astype('f'),ink.astype('f'),uv.astype('f')
